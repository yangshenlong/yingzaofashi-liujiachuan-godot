class_name ApiConfigDialog
extends Window

## 面向零代码基础学生的《API 配置与模型管理》可视化弹窗
## - 内置 DeepSeek / 智谱 GLM / 通义千问 / Kimi / OpenAI / Anthropic / 自定义兼容接口
## - API Key 掩码输入 + 显示/隐藏切换，仅保存至 user://llm_user_config.json
## - 已保存密钥不回填明文；关闭窗口即清空输入；仅「同厂商且同地址」留空时才沿用已存密钥
## - Base URL 校验（拒绝空/格式异常/疑似夹带密钥的地址）；测试结果仅 2xx 记为成功
## - 支持一键测试真实 HTTP 状态码与延迟、清除本地密钥、随时退回离线模式

const VENDOR_ORDER := ["deepseek", "zhipu", "dashscope", "kimi", "openai", "anthropic", "custom_openai"]

# 状态/提示面板固定深色底 + 亮色文字：浅色主题下对比度同样达标
const COLOR_STATUS_SUCCESS := Color(0.45, 0.92, 0.62)
const COLOR_STATUS_WARN := Color(1.0, 0.86, 0.5)
const COLOR_STATUS_ERROR := Color(1.0, 0.58, 0.52)
const COLOR_STATUS_INFO := Color(0.82, 0.9, 1.0)
const COLOR_PANEL_BG := Color(0.12, 0.15, 0.19)
const WINDOW_MIN_SIZE := Vector2i(380, 420)
const WINDOW_PREFERRED_SIZE := Vector2i(560, 470)

var llm_client: LLMClient
var _saved_cfg: Dictionary = {} # 最近一次读取/保存成功的本地配置（密钥仅内部使用，绝不回填/展示明文）

var _vendor_opt: OptionButton
var _base_url_edit: LineEdit
var _model_edit: LineEdit
var _key_edit: LineEdit
var _show_key_btn: Button
var _temp_spin: SpinBox
var _max_tokens_spin: SpinBox
var _status_lbl: Label
var _test_btn: Button


func _init() -> void:
	title = "API 配置与模型管理（仅存本地 user://）"
	size = WINDOW_PREFERRED_SIZE
	min_size = WINDOW_MIN_SIZE
	unresizable = false
	transient = true
	exclusive = true
	visible = false
	close_requested.connect(func(): hide())
	visibility_changed.connect(_on_visibility_changed)
	_build_ui()


func setup(client: LLMClient) -> void:
	llm_client = client
	if llm_client != null and not llm_client.connection_tested.is_connected(_on_connection_tested):
		llm_client.connection_tested.connect(_on_connection_tested)
	load_current_values()


func open_dialog() -> void:
	load_current_values()
	_clamp_size_to_screen()
	popup_centered()


func load_current_values() -> void:
	if llm_client == null:
		return
	var saved := llm_client.load_user_config()
	_saved_cfg = saved.duplicate(true)
	var vendor := str(saved.get("vendor", "deepseek"))
	var vidx := VENDOR_ORDER.find(vendor)
	if vidx < 0:
		vidx = 0
		vendor = VENDOR_ORDER[0]
	_vendor_opt.selected = vidx
	var preset: Dictionary = LLMClient.VENDOR_PRESETS.get(vendor, {})
	_base_url_edit.text = str(saved.get("base_url", preset.get("base_url", "")))
	_model_edit.text = str(saved.get("model", preset.get("model", "")))
	_reset_key_input()
	_temp_spin.value = float(saved.get("temperature", 0.15))
	_max_tokens_spin.value = float(saved.get("max_tokens", 2400))

	if str(saved.get("api_key", "")).strip_edges() != "":
		_show_status("已加载本地配置（user://llm_user_config.json），当前密钥：%s。留空 Key 保存且厂商、地址均未改动时，继续沿用已存密钥。" % LLMClient.get_masked_key(str(saved.get("api_key", ""))), COLOR_STATUS_SUCCESS)
	else:
		_show_status("当前未保存 API Key。不填 Key 也可完整使用离线 GraphRAG 图谱检索与溯源问答。", COLOR_STATUS_WARN)


func _build_ui() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_bottom", 14)
	add_child(margin)

	# 小屏适配：内容区可纵向滚动，缩小窗口时全部控件仍可操作
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_child(scroll)

	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 10)
	scroll.add_child(vb)

	var notice_panel := _make_dark_panel()
	vb.add_child(notice_panel)
	var notice := Label.new()
	notice.text = "安全承诺：密钥仅写入本机 user://llm_user_config.json，绝不写入工程 res://、日志或报错弹窗。"
	notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	notice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	notice.add_theme_font_size_override("font_size", 12)
	notice.add_theme_color_override("font_color", COLOR_STATUS_INFO)
	notice_panel.add_child(notice)

	# 厂商预设
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 8)
	vb.add_child(g)

	g.add_child(_make_lbl("厂商预设："))
	_vendor_opt = OptionButton.new()
	_vendor_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for vk in VENDOR_ORDER:
		_vendor_opt.add_item(str(LLMClient.VENDOR_PRESETS[vk]["label"]))
	_vendor_opt.item_selected.connect(_on_vendor_selected)
	g.add_child(_vendor_opt)

	g.add_child(_make_lbl("Base URL："))
	_base_url_edit = LineEdit.new()
	_base_url_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_base_url_edit.placeholder_text = "https://api.deepseek.com/v1"
	_base_url_edit.text_changed.connect(func(_value: String) -> void:
		if _key_edit != null and not _key_edit.text.is_empty():
			_reset_key_input()
			_show_status("地址已修改，已清空刚才输入的密钥。请核对地址后重新填写。", COLOR_STATUS_WARN)
	)
	g.add_child(_base_url_edit)

	g.add_child(_make_lbl("Model Name："))
	_model_edit = LineEdit.new()
	_model_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_model_edit.placeholder_text = "deepseek-chat"
	g.add_child(_model_edit)

	g.add_child(_make_lbl("API Key："))
	var key_hb := HBoxContainer.new()
	key_hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_key_edit = LineEdit.new()
	_key_edit.secret = true
	_key_edit.placeholder_text = "粘贴您的 API Key（可留空使用离线模式）"
	_key_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	key_hb.add_child(_key_edit)
	_show_key_btn = Button.new()
	_show_key_btn.text = "显示"
	_show_key_btn.pressed.connect(func():
		_key_edit.secret = not _key_edit.secret
		_show_key_btn.text = "隐藏" if not _key_edit.secret else "显示"
	)
	key_hb.add_child(_show_key_btn)
	g.add_child(key_hb)

	g.add_child(_make_lbl("Temperature："))
	_temp_spin = SpinBox.new()
	_temp_spin.min_value = 0.0
	_temp_spin.max_value = 1.5
	_temp_spin.step = 0.05
	_temp_spin.value = 0.15
	g.add_child(_temp_spin)

	g.add_child(_make_lbl("Max Tokens："))
	_max_tokens_spin = SpinBox.new()
	_max_tokens_spin.min_value = 256
	_max_tokens_spin.max_value = 8192
	_max_tokens_spin.step = 16
	_max_tokens_spin.value = 2400
	g.add_child(_max_tokens_spin)

	var status_panel := _make_dark_panel()
	status_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_child(status_panel)
	_status_lbl = Label.new()
	_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_lbl.custom_minimum_size = Vector2(0, 48)
	_status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_lbl.add_theme_color_override("font_color", COLOR_STATUS_INFO)
	status_panel.add_child(_status_lbl)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(spacer)

	# 小屏适配：按钮 2×2 网格均分宽度，窄窗口不溢出、不失效
	var btn_grid := GridContainer.new()
	btn_grid.columns = 2
	btn_grid.add_theme_constant_override("h_separation", 8)
	btn_grid.add_theme_constant_override("v_separation", 8)
	vb.add_child(btn_grid)

	_test_btn = _make_action_btn("一键测试连接")
	_test_btn.pressed.connect(_on_test_pressed)
	btn_grid.add_child(_test_btn)

	var save_btn := _make_action_btn("保存至本地")
	save_btn.pressed.connect(_on_save_pressed)
	btn_grid.add_child(save_btn)

	var clear_btn := _make_action_btn("清除本地密钥")
	clear_btn.pressed.connect(_on_clear_pressed)
	btn_grid.add_child(clear_btn)

	var offline_btn := _make_action_btn("暂不填Key(离线)")
	offline_btn.pressed.connect(func():
		if llm_client != null:
			llm_client.set_provider("offline_deterministic")
		hide()
	)
	btn_grid.add_child(offline_btn)


func _make_lbl(txt: String) -> Label:
	var l := Label.new()
	l.text = txt
	return l


func _make_action_btn(txt: String) -> Button:
	var b := Button.new()
	b.text = txt
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return b


func _make_dark_panel() -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = COLOR_PANEL_BG
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(10)
	p.add_theme_stylebox_override("panel", sb)
	return p


func _show_status(txt: String, color: Color) -> void:
	_status_lbl.text = txt
	_status_lbl.add_theme_color_override("font_color", color)


func _on_visibility_changed() -> void:
	if visible:
		return
	_saved_cfg.clear()
	_reset_key_input()


func _reset_key_input() -> void:
	if _key_edit != null:
		_key_edit.text = ""
		_key_edit.secret = true
	if _show_key_btn != null:
		_show_key_btn.text = "显示"


func _clamp_size_to_screen() -> void:
	var usable := DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())
	if usable.size.x <= 0 or usable.size.y <= 0:
		return
	var w := mini(size.x, usable.size.x - 16)
	var h := mini(size.y, usable.size.y - 16)
	size = Vector2i(maxi(w, WINDOW_MIN_SIZE.x), maxi(h, WINDOW_MIN_SIZE.y))


func _collect_form() -> Dictionary:
	var vk: String = VENDOR_ORDER[clampi(_vendor_opt.selected, 0, VENDOR_ORDER.size() - 1)]
	var preset: Dictionary = LLMClient.VENDOR_PRESETS[vk]
	return {
		"vendor": vk,
		"protocol": str(preset.get("protocol", "openai_chat")),
		"endpoint_path": str(preset.get("endpoint_path", "/chat/completions")),
		"base_url": _base_url_edit.text.strip_edges(),
		"model": _model_edit.text.strip_edges(),
		"api_key": _resolve_api_key(_key_edit.text),
		"temperature": _temp_spin.value,
		"max_tokens": int(_max_tokens_spin.value)
	}


## 密钥留空继承规则：仅当「厂商一致 且 Base URL 一致」时沿用已保存密钥；
## 换厂商或换地址绝不携带旧密钥，避免密钥被发往非预期服务端。
func _resolve_api_key(typed_raw: String) -> String:
	var typed := typed_raw.strip_edges()
	if typed != "":
		return typed
	var saved_key := str(_saved_cfg.get("api_key", "")).strip_edges()
	if saved_key == "":
		return ""
	var vendor: String = VENDOR_ORDER[clampi(_vendor_opt.selected, 0, VENDOR_ORDER.size() - 1)]
	var same_vendor := str(_saved_cfg.get("vendor", "")) == vendor
	var saved_url := str(_saved_cfg.get("base_url", "")).strip_edges()
	var same_address := saved_url != "" and saved_url == _base_url_edit.text.strip_edges()
	return saved_key if (same_vendor and same_address) else ""


## 校验 Base URL；返回空串表示可用，否则返回面向学生的错误说明（不含任何密钥内容）
func _base_url_error(raw_url: String) -> String:
	var u := raw_url.strip_edges()
	if u == "":
		return "✗ Base URL 不能为空，请填写所选厂商的接口地址（切换厂商预设可自动填入）。"
	if u.length() > 2048:
		return "✗ Base URL 过长，请检查是否把密钥或日志误粘贴进地址栏。"
	if u.contains(" ") or u.contains("\t") or u.contains("\r") or u.contains("\n"):
		return "✗ Base URL 不能包含空格或换行，请重新完整粘贴地址。"
	if u.contains("@"):
		return "✗ 地址中含 @，疑似把密钥写进了 URL。请仅在 API Key 输入框填写密钥。"
	var is_https := u.begins_with("https://")
	var is_http := u.begins_with("http://")
	if not is_https and not is_http:
		return "✗ Base URL 需以 https:// 开头（本机调试可用 http://），请检查协议头。"
	var rest := u.substr(8 if is_https else 7)
	var host := rest.split("/", true, 1)[0].split("?", true, 1)[0].trim_suffix("/")
	var port_split := host.split(":")
	if port_split.size() > 2 or (port_split.size() == 2 and (not port_split[1].is_valid_int() or int(port_split[1]) < 1 or int(port_split[1]) > 65535)):
		return "✗ Base URL 主机或端口格式无效，请核对地址。"
	var hostname := port_split[0]
	if hostname.is_empty():
		return "✗ Base URL 缺少主机名，请检查地址。"
	var is_local := hostname == "localhost" or hostname.begins_with("127.")
	if not is_local and not hostname.contains("."):
		return "✗ Base URL 主机名缺少域名（如 api.deepseek.com），请核对地址。"
	if is_http and not is_local:
		return "✗ 远程接口必须使用 https://；明文 http 仅允许 localhost / 127.x 本机调试。"
	return ""


func _on_vendor_selected(idx: int) -> void:
	_reset_key_input()
	var vk: String = VENDOR_ORDER[clampi(idx, 0, VENDOR_ORDER.size() - 1)]
	var preset: Dictionary = LLMClient.VENDOR_PRESETS[vk]
	_base_url_edit.text = str(preset.get("base_url", ""))
	_model_edit.text = str(preset.get("model", ""))
	_show_status("已切换预设：%s（请填入对应 API Key 后测试并保存）" % str(preset.get("label", vk)), COLOR_STATUS_INFO)


func _on_test_pressed() -> void:
	if llm_client == null:
		return
	var url_err := _base_url_error(_base_url_edit.text)
	if url_err != "":
		_show_status(url_err, COLOR_STATUS_ERROR)
		return
	_test_btn.disabled = true
	_show_status("正在发起 16-token 轻量连通性探测，请稍候……（界面与日志均不展示密钥）", COLOR_STATUS_WARN)
	llm_client.test_connection(_collect_form())


func _on_connection_tested(ok: bool, http_status: int, _latency_ms: int, message: String) -> void:
	_test_btn.disabled = false
	# 防误报：仅 2xx 允许呈现“成功”；异常空消息一律按失败处理
	if ok and (http_status < 200 or http_status > 299):
		ok = false
		message = "✗ 测试未通过：接口返回 HTTP %d，不属于成功状态码，请核对地址与模型名。" % http_status
	if not ok and message.strip_edges() == "":
		message = "✗ 连接测试失败（未收到有效响应），请检查网络与地址。"
	_show_status(message, COLOR_STATUS_SUCCESS if ok else COLOR_STATUS_ERROR)


func _on_save_pressed() -> void:
	if llm_client == null:
		return
	var url_err := _base_url_error(_base_url_edit.text)
	if url_err != "":
		_show_status(url_err, COLOR_STATUS_ERROR)
		return
	var cfg := _collect_form()
	var ok := llm_client.save_user_config(cfg)
	if ok:
		_saved_cfg = cfg.duplicate(true)
		_reset_key_input()
		var eff_key := str(cfg["api_key"])
		if eff_key != "":
			_show_status("✓ 已安全保存至 user://llm_user_config.json（当前密钥：%s），已启用在线问答模式。" % LLMClient.get_masked_key(eff_key), COLOR_STATUS_SUCCESS)
		else:
			_show_status("✓ 已保存配置（未填 Key，保持离线图谱模式）。", COLOR_STATUS_SUCCESS)
	else:
		_show_status("✗ 保存失败：无法写入 user://llm_user_config.json。", COLOR_STATUS_ERROR)


func _on_clear_pressed() -> void:
	if llm_client == null:
		return
	llm_client.clear_user_config()
	_saved_cfg.clear()
	_reset_key_input()
	_show_status("✓ 已清除本地密钥，平台已自动切回离线 GraphRAG 模式。", COLOR_STATUS_WARN)
