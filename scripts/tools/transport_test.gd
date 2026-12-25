extends SceneTree

## LLM 客户端离线传输专项测试（零网络 / 零真实密钥 / 零磁盘写入）
## 运行：Godot_console.exe --headless --path <工程目录> --script res://scripts/tools/transport_test.gd
## 隔离三保障：内存配置后端（不触 user:// 磁盘）+ 屏蔽环境变量凭证 + 模拟传输（全程不调用 HTTPRequest.request）。
## 覆盖：OpenAI/Anthropic 请求体与头构建、双协议文本解析、HTTP 失败/发送失败回退、busy 拒绝、取消与恢复。

const FAKE_KEY := "sk-selftest-fake-0000-not-real"
const FB := "离线兜底文本"

var _passed: int = 0
var _failed: int = 0
var _emitted: Array[Dictionary] = []


func _initialize() -> void:
	call_deferred("_run")


func _assert(cond: bool, label: String, detail: String = "") -> void:
	if cond:
		_passed += 1
		print("  [PASS] ", label)
	else:
		_failed += 1
		push_error("  [FAIL] %s %s" % [label, detail])


func _on_resp(ok: bool, text: String, meta: Dictionary) -> void:
	_emitted.append({"ok": ok, "text": text, "meta": meta})


func _last_meta() -> Dictionary:
	return _emitted[_emitted.size() - 1]["meta"] if not _emitted.is_empty() else {}


func _last_text() -> String:
	return _emitted[_emitted.size() - 1]["text"] if not _emitted.is_empty() else ""


func _run() -> void:
	print("=== LLM 离线传输专项测试 ===")
	var c := LLMClient.new()
	c.enable_memory_config_store({})
	c._env_credentials_enabled = false
	c.ensure_initialized()
	c.response_received.connect(_on_resp)
	c._offline_transport_sim = true

	# —— T1 OpenAI：请求体/端点构建 + 模拟发送失败回退 ——
	c.active_provider = "openai"
	c.user_config = {"vendor": "openai", "api_key": FAKE_KEY, "base_url": "https://example.invalid/v1/", "model": "selftest-model", "temperature": 0.3, "max_tokens": 512}
	c.send_chat("系统提示", "用户提问", FB)
	var ob: Dictionary = c._last_outbound
	_assert(str(ob.get("endpoint")) == "https://example.invalid/v1/chat/completions", "OpenAI endpoint 拼接（trim 尾斜杠）", str(ob.get("endpoint")))
	var pl: Dictionary = ob.get("payload", {})
	var msgs: Array = pl.get("messages", [])
	_assert(str(pl.get("model")) == "selftest-model" and msgs.size() == 2 and str(msgs[0].get("role")) == "system" and str(msgs[1].get("role")) == "user", "OpenAI payload 双消息结构", "")
	_assert(int(pl.get("max_tokens", 0)) == 512 and not str(pl).contains("api_key"), "OpenAI 参数生效且 payload 无密钥字段", "")
	var oh := c._build_http_payload("openai_chat", FAKE_KEY, "m", "s", "u", 0.1, 100)["headers"] as PackedStringArray
	_assert(oh.has("Authorization: Bearer " + FAKE_KEY) and not Array(oh).any(func(h: String) -> bool: return h.begins_with("x-api-key")), "OpenAI 头仅 Bearer 认证", "")
	_assert(c.is_busy() == false and str(_last_meta().get("mode")) == "fallback_request_err", "发送失败→回退且 busy 恢复", str(_last_meta().get("mode")))
	_assert(_last_text().contains(FB), "发送失败回退含兜底文本", "")

	# —— T2 Anthropic：预设端点/头构建 + 模拟 200 成功解析 ——
	c.active_provider = "anthropic"
	c.user_config = {"vendor": "anthropic", "api_key": FAKE_KEY, "model": "selftest-claude"}
	c.send_chat("系统提示", "用户提问", FB)
	_assert(str(c._last_outbound.get("endpoint")) == "https://api.anthropic.com/v1/messages", "Anthropic endpoint 预设拼接", str(c._last_outbound.get("endpoint")))
	var ap: Dictionary = c._last_outbound.get("payload", {})
	var am: Array = ap.get("messages", [])
	_assert(str(ap.get("system")) == "系统提示" and am.size() == 1 and str(am[0].get("role")) == "user", "Anthropic payload system 顶层+单 user 消息", "")
	var ah := c._build_http_payload("anthropic_messages", FAKE_KEY, "m", "s", "u", 0.1, 100)["headers"] as PackedStringArray
	_assert(ah.has("x-api-key: " + FAKE_KEY) and ah.has("anthropic-version: 2023-06-01") and not Array(ah).any(func(h: String) -> bool: return h.begins_with("Authorization")), "Anthropic 头 x-api-key+版本", "")
	var a_body := JSON.stringify({"content": [{"type": "text", "text": "  柱顶黄钟  "}, {"type": "tool_use", "text": "NO"}]}).to_utf8_buffer()
	c._busy = true
	c._on_request_completed(HTTPRequest.RESULT_SUCCESS, 200, PackedStringArray(), a_body)
	_assert(c.is_busy() == false and str(_last_meta().get("mode")) == "live_llm_api", "Anthropic 200→live 且 busy 恢复", str(_last_meta().get("mode")))
	_assert(_last_text() == "柱顶黄钟", "Anthropic text 块解析+trim", _last_text())

	# —— T3~T7 OpenAI 解析与各类失败模拟（直接驱动传输回调）——
	c._pending_meta = {"provider": "openai", "protocol": "openai_chat", "model": "selftest-model", "fallback_text": FB}
	var o_body := JSON.stringify({"choices": [{"message": {"role": "assistant", "content": " 铺作承托梁架 "}}]}).to_utf8_buffer()
	c._busy = true
	c._on_request_completed(HTTPRequest.RESULT_SUCCESS, 200, PackedStringArray(), o_body)
	_assert(_last_text() == "铺作承托梁架" and str(_last_meta().get("mode")) == "live_llm_api", "OpenAI choices 解析", _last_text())

	c._busy = true
	c._on_request_completed(HTTPRequest.RESULT_SUCCESS, 401, PackedStringArray(), PackedByteArray())
	_assert(str(_last_meta().get("mode")) == "fallback_http_error" and _last_text().contains("认证失败") and _last_text().contains(FB), "HTTP 401→回退+认证提示+兜底", "")

	c._busy = true
	c._on_request_completed(HTTPRequest.RESULT_CONNECTION_ERROR, 0, PackedStringArray(), PackedByteArray())
	_assert(str(_last_meta().get("mode")) == "fallback_http_error" and c.is_busy() == false, "连接失败→回退且 busy 恢复", "")

	c._busy = true
	c._on_request_completed(HTTPRequest.RESULT_SUCCESS, 200, PackedStringArray(), "}{坏数据".to_utf8_buffer())
	_assert(str(_last_meta().get("mode")) == "fallback_parse_error" and _last_text() == FB, "坏 JSON→兜底原文", "")

	var e_body := JSON.stringify({"choices": [{"message": {"content": "  "}}]}).to_utf8_buffer()
	c._busy = true
	c._on_request_completed(HTTPRequest.RESULT_SUCCESS, 200, PackedStringArray(), e_body)
	_assert(str(_last_meta().get("mode")) == "fallback_empty_answer" and _last_text() == FB, "空答案→兜底", "")

	# —— T8/T9 busy 拒绝、取消与恢复 ——
	var ep_before := str(c._last_outbound.get("endpoint", ""))
	c._busy = true
	c.send_chat("x", "y", "z")
	_assert(_emitted[_emitted.size() - 1]["ok"] == false and _last_text().contains("稍候") and str(c._last_outbound.get("endpoint", "")) == ep_before, "busy 期间拒绝新请求且不外发", "")
	c.cancel_active_request()
	_assert(str(_last_meta().get("mode")) == "cancelled_fallback" and c.is_busy() == false, "取消→cancelled_fallback 且 busy 恢复", "")
	c.active_provider = "offline_deterministic"
	c.send_chat("s", "u", FB)
	_assert(_emitted[_emitted.size() - 1]["ok"] == true and str(_last_meta().get("mode")) == "offline" and c.is_busy() == false, "取消后可立即再请求", "")

	# —— T10 无 Key 回退（环境变量凭证已屏蔽）——
	c.active_provider = "openai"
	c.user_config = {}
	c.send_chat("s", "u", FB)
	_assert(_emitted[_emitted.size() - 1]["ok"] == true and str(_last_meta().get("mode")) == "fallback_no_key", "无 Key→离线回退不发网", "")

	# —— T11 静态纯函数直测 ——
	var mp: Variant = JSON.parse_string(JSON.stringify({"content": [{"type": "text", "text": "甲"}, {"type": "text", "text": "乙"}]}))
	_assert(LLMClient._parse_answer_text("anthropic_messages", mp) == "甲\n乙", "静态解析：多块拼接", LLMClient._parse_answer_text("anthropic_messages", mp))
	_assert(LLMClient._parse_answer_text("openai_chat", "非字典") == "", "静态解析：非字典防呆", "")

	# —— T12 存储隔离与密钥零泄漏审计 ——
	var saved: bool = c.save_user_config({"vendor": "anthropic", "api_key": FAKE_KEY})
	_assert(saved and c.is_memory_config_store() and c.load_user_config().get("vendor") == "anthropic", "内存配置后端：全程零磁盘写入", "")
	var leak := false
	for e: Dictionary in _emitted:
		if str(e["text"]).contains(FAKE_KEY) or str(e["meta"]).contains(FAKE_KEY):
			leak = true
	_assert(not leak and not str(c._last_outbound).contains(FAKE_KEY), "全部输出/捕获不含密钥", "")

	_test_config_dialog(c)
	c.free()
	print("=== 结果：%d 通过 / %d 失败 ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)

func _test_config_dialog(client: LLMClient) -> void:
	var address := "https://example.invalid/v1"
	client.save_user_config({"vendor": "openai", "api_key": FAKE_KEY, "base_url": address, "model": "offline-test"})
	var dialog := ApiConfigDialog.new()
	root.add_child(dialog)
	dialog.setup(client)
	dialog.open_dialog()
	_assert(dialog._key_edit.secret and dialog._key_edit.text.is_empty() and not dialog._status_lbl.text.contains(FAKE_KEY), "打开配置仅显示掩码，输入框留空")
	_assert(dialog._collect_form().api_key == FAKE_KEY, "同厂商同地址留空可沿用")
	dialog._key_edit.text = "temporary-input"
	dialog._show_key_btn.pressed.emit()
	dialog._base_url_edit.text = "https://second.invalid/v1"
	dialog._base_url_edit.text_changed.emit(dialog._base_url_edit.text)
	_assert(dialog._key_edit.secret and dialog._collect_form().api_key == "", "修改地址清空待保存输入，禁用旧密钥")
	dialog._key_edit.text = "temporary-input"
	var next_vendor := ApiConfigDialog.VENDOR_ORDER.find("anthropic")
	dialog._vendor_opt.select(next_vendor)
	dialog._vendor_opt.item_selected.emit(next_vendor)
	_assert(dialog._key_edit.text.is_empty() and dialog._collect_form().api_key == "", "切换厂商清空输入")
	dialog._base_url_edit.text = address
	_assert(dialog._collect_form().api_key == "", "同地址不同厂商也不沿用")
	dialog._key_edit.text = "temporary-input"
	dialog._show_key_btn.pressed.emit()
	dialog._on_save_pressed()
	_assert(dialog._key_edit.secret and dialog._key_edit.text.is_empty() and client.load_user_config().get("api_key") == "temporary-input", "内存保存后清空输入并复位掩码")
	dialog._key_edit.text = "discard-me"
	dialog._show_key_btn.pressed.emit()
	dialog.close_requested.emit()
	_assert(not dialog.visible and dialog._key_edit.secret and dialog._key_edit.text.is_empty() and dialog._saved_cfg.is_empty(), "关闭清空输入与弹窗配置副本")
	dialog.open_dialog()
	_assert(dialog._collect_form().api_key == "temporary-input" and dialog._key_edit.text.is_empty(), "再次打开读取内存配置，放弃未保存内容")
	dialog._on_clear_pressed()
	_assert(client.load_user_config().is_empty() and dialog._collect_form().api_key == "", "清除后不再沿用")
	dialog.free()
