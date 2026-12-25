class_name LLMClient
extends Node

## 多供应商大模型直连客户端（Godot 4.8 原生 HTTPRequest）
## v1.0.0：支持学生零代码自助配置 API Key（DeepSeek / 智谱 / 通义千问 / Kimi / OpenAI / Anthropic / 自定义兼容接口）
## 【安全红线】：
## - 学生密钥仅读写至用户本地目录 user://llm_user_config.json，严禁写入 res:// 工程目录；
## - 严禁在源码、日志、print/push_warning/push_error 或报错弹窗中明文输出任何 API Key / Token；
## - 未配置 Key、断网、超时或接口异常时，自动无缝回退至内置 GraphRAG 确定性合成引擎。

signal response_received(ok: bool, text: String, meta: Dictionary)
signal connection_tested(ok: bool, http_status: int, latency_ms: int, message: String)
signal config_changed()

const USER_CONFIG_PATH := "user://llm_user_config.json"

const VENDOR_PRESETS := {
	"deepseek": {
		"label": "DeepSeek（推荐 · 性价比高）",
		"protocol": "openai_chat",
		"base_url": "https://api.deepseek.com/v1",
		"endpoint_path": "/chat/completions",
		"model": "deepseek-chat",
		"api_key_env": "DEEPSEEK_API_KEY"
	},
	"zhipu": {
		"label": "智谱 GLM（BigModel）",
		"protocol": "openai_chat",
		"base_url": "https://open.bigmodel.cn/api/paas/v4",
		"endpoint_path": "/chat/completions",
		"model": "glm-4-plus",
		"api_key_env": "ZHIPU_API_KEY"
	},
	"dashscope": {
		"label": "通义千问（阿里云 DashScope）",
		"protocol": "openai_chat",
		"base_url": "https://dashscope.aliyuncs.com/compatible-mode/v1",
		"endpoint_path": "/chat/completions",
		"model": "qwen-plus",
		"api_key_env": "DASHSCOPE_API_KEY"
	},
	"kimi": {
		"label": "月之暗面 Kimi（Moonshot）",
		"protocol": "openai_chat",
		"base_url": "https://api.moonshot.cn/v1",
		"endpoint_path": "/chat/completions",
		"model": "moonshot-v1-8k",
		"api_key_env": "MOONSHOT_API_KEY"
	},
	"openai": {
		"label": "OpenAI",
		"protocol": "openai_chat",
		"base_url": "https://api.openai.com/v1",
		"endpoint_path": "/chat/completions",
		"model": "gpt-4o-mini",
		"api_key_env": "OPENAI_API_KEY"
	},
	"anthropic": {
		"label": "Anthropic Claude",
		"protocol": "anthropic_messages",
		"base_url": "https://api.anthropic.com",
		"endpoint_path": "/v1/messages",
		"model": "claude-sonnet-4-20250514",
		"api_key_env": "ANTHROPIC_API_KEY",
		"fallback_api_key_env": "ANTHROPIC_AUTH_TOKEN"
	},
	"custom_openai": {
		"label": "自定义 OpenAI 兼容接口",
		"protocol": "openai_chat",
		"base_url": "",
		"endpoint_path": "/chat/completions",
		"model": "",
		"api_key_env": "OPENAI_API_KEY"
	}
}

var active_provider: String = "offline_deterministic"
var provider_configs: Dictionary = {}
var user_config: Dictionary = {}
var _runtime_ephemeral_key: String = ""
var _http: HTTPRequest
var _test_http: HTTPRequest
var _busy: bool = false
var _testing: bool = false
var _pending_meta: Dictionary = {}
var _test_start_msec: int = 0
var user_config_path: String = USER_CONFIG_PATH # 可注入重定向的密钥配置路径（仅允许 user:// 前缀）
var _memory_config_store: Dictionary = {} # 内存注入后端（enable_memory_config_store 后启用）
var _use_memory_config_store: bool = false
var _env_credentials_enabled: bool = true # 置 false 时屏蔽环境变量凭证解析（回归测试零网络保障）
var _offline_transport_sim: bool = false # 测试注入：true 时禁止真实 HTTP 发出（send_chat 走模拟发送失败路径）
var _last_outbound: Dictionary = {} # 测试注入：记录最近一次待发 endpoint/payload（不含含密钥的请求头）


## —— 测试注入后端：将密钥配置读写重定向到内存字典（生产默认关闭，行为不变）——
func enable_memory_config_store(store: Dictionary = {}) -> void:
	_use_memory_config_store = true
	_memory_config_store = store


func disable_memory_config_store() -> void:
	_use_memory_config_store = false
	_memory_config_store = {}


func is_memory_config_store() -> bool:
	return _use_memory_config_store


## 重定向密钥配置文件路径（仅允许 user:// 前缀，严禁写入 res:// 工程目录）
func set_user_config_path(path: String) -> void:
	if path == USER_CONFIG_PATH or (path.begins_with("user://regression_tmp_llm_") and path.get_file() == "llm_user_config.json" and path.simplify_path() == path):
		user_config_path = path


func _ready() -> void:
	ensure_initialized()


func ensure_initialized() -> void:
	if _http == null:
		_http = HTTPRequest.new()
		_http.name = "LLMHTTPRequest"
		_http.timeout = 60.0
		add_child(_http)
		_http.request_completed.connect(_on_request_completed)
	if _test_http == null:
		_test_http = HTTPRequest.new()
		_test_http.name = "LLMTestHTTPRequest"
		_test_http.timeout = 20.0
		add_child(_test_http)
		_test_http.request_completed.connect(_on_test_completed)


func configure_from_dict(cfg: Dictionary) -> void:
	if cfg.has("providers") and cfg["providers"] is Dictionary:
		provider_configs = (cfg["providers"] as Dictionary).duplicate(true)
	# 优先加载用户本地配置 user://llm_user_config.json
	var loaded := load_user_config()
	if not loaded.is_empty():
		user_config = loaded
		var vp := str(loaded.get("vendor", "deepseek"))
		if str(loaded.get("api_key", "")).strip_edges() != "":
			active_provider = vp
		else:
			active_provider = "offline_deterministic"
	elif cfg.has("active_provider"):
		var cand := str(cfg["active_provider"])
		# 默认若有环境变量凭证则用之，否则柔和保持离线图谱模式
		if cand != "" and _resolve_env_key_for_provider(cand) != "":
			active_provider = cand
		else:
			active_provider = "offline_deterministic"


func load_user_config() -> Dictionary:
	if _use_memory_config_store:
		var mem_raw := str(_memory_config_store.get("payload", ""))
		if mem_raw == "":
			return {}
		var mem_parsed = _parse_json_silently(mem_raw)
		return (mem_parsed as Dictionary).duplicate(true) if (mem_parsed is Dictionary) else {}
	if not FileAccess.file_exists(user_config_path):
		return {}
	var txt := FileAccess.get_file_as_string(user_config_path)
	var parsed = _parse_json_silently(txt)
	if parsed is Dictionary:
		return (parsed as Dictionary).duplicate(true)
	return {}


func save_user_config(cfg: Dictionary) -> bool:
	var clean := {
		"vendor": str(cfg.get("vendor", "deepseek")),
		"protocol": str(cfg.get("protocol", _preset_val(str(cfg.get("vendor", "deepseek")), "protocol", "openai_chat"))),
		"base_url": str(cfg.get("base_url", _preset_val(str(cfg.get("vendor", "deepseek")), "base_url", ""))).strip_edges(),
		"endpoint_path": str(cfg.get("endpoint_path", _preset_val(str(cfg.get("vendor", "deepseek")), "endpoint_path", "/chat/completions"))).strip_edges(),
		"model": str(cfg.get("model", _preset_val(str(cfg.get("vendor", "deepseek")), "model", ""))).strip_edges(),
		"api_key": str(cfg.get("api_key", "")).strip_edges(),
		"temperature": clampf(float(cfg.get("temperature", 0.15)), 0.0, 1.5),
		"max_tokens": clampi(int(cfg.get("max_tokens", 2400)), 256, 8192),
		"updated_at": Time.get_datetime_string_from_system(false, true)
	}
	var json_txt := JSON.stringify(clean, "  ")
	if _use_memory_config_store:
		_memory_config_store["payload"] = json_txt
	else:
		var f := FileAccess.open(user_config_path, FileAccess.WRITE)
		if f == null:
			return false
		f.store_string(json_txt)
		f.close()
	user_config = clean
	if clean["api_key"] != "":
		active_provider = clean["vendor"]
	else:
		active_provider = "offline_deterministic"
	config_changed.emit()
	return true


func clear_user_config() -> bool:
	user_config.clear()
	_runtime_ephemeral_key = ""
	active_provider = "offline_deterministic"
	if _use_memory_config_store:
		_memory_config_store.clear()
		config_changed.emit()
		return true
	if FileAccess.file_exists(user_config_path):
		var err := DirAccess.remove_absolute(ProjectSettings.globalize_path(user_config_path))
		config_changed.emit()
		return err == OK
	config_changed.emit()
	return true


func has_saved_user_key() -> bool:
	var cfg := user_config if not user_config.is_empty() else load_user_config()
	return str(cfg.get("api_key", "")).strip_edges() != ""


static func get_masked_key(raw: String) -> String:
	var k := raw.strip_edges()
	if k == "":
		return "（未设置）"
	if k.length() <= 8:
		return "****" + k.substr(maxi(k.length() - 2, 0))
	return k.substr(0, 3) + "****" + k.substr(k.length() - 4)


func set_provider(provider_name: String) -> void:
	if provider_name == "offline_deterministic" or VENDOR_PRESETS.has(provider_name) or provider_configs.has(provider_name):
		active_provider = provider_name
		config_changed.emit()


func set_ephemeral_runtime_key(key_value: String) -> void:
	_runtime_ephemeral_key = key_value.strip_edges()


func is_busy() -> bool:
	return _busy


func is_online_ready() -> bool:
	return active_provider != "offline_deterministic" and has_credentials_for_active_provider()


func has_credentials_for_active_provider() -> bool:
	if active_provider == "offline_deterministic":
		return true
	var eff := _get_effective_settings(active_provider)
	return str(eff.get("api_key", "")).strip_edges() != ""


func get_active_model_name() -> String:
	if active_provider == "offline_deterministic":
		return "builtin_graphrag_synthesizer"
	var eff := _get_effective_settings(active_provider)
	var m := str(eff.get("model", "")).strip_edges()
	return m if m != "" else "unknown"


func get_status_summary() -> String:
	if active_provider == "offline_deterministic":
		return "离线图谱模式（免 Key 可用）"
	if has_credentials_for_active_provider():
		var eff := _get_effective_settings(active_provider)
		var vlabel := str(VENDOR_PRESETS.get(active_provider, {}).get("label", active_provider)).split("（")[0]
		return "在线 · %s / %s（密钥 %s）" % [vlabel, get_active_model_name(), get_masked_key(str(eff.get("api_key", "")))]
	return "未设 Key（自动回退离线模式）"


func cancel_active_request() -> void:
	if _busy and _http != null:
		_http.cancel_request()
		_busy = false
		var fallback := str(_pending_meta.get("fallback_text", ""))
		response_received.emit(true, "[已取消远端请求，已切换内置 GraphRAG 离线引擎]\n\n" + fallback, {
			"provider": "offline_deterministic",
			"model": "cancelled_fallback",
			"mode": "cancelled_fallback"
		})


func send_chat(system_prompt: String, user_prompt: String, fallback_text: String = "") -> void:
	ensure_initialized()
	if _busy:
		response_received.emit(false, "智能体正在生成回答，请稍候或点击“取消请求”。", {"provider": active_provider})
		return

	if active_provider == "offline_deterministic":
		response_received.emit(true, fallback_text, {
			"provider": "offline_deterministic",
			"model": "builtin_graphrag_synthesizer",
			"mode": "offline"
		})
		return

	var eff := _get_effective_settings(active_provider)
	var api_key := str(eff.get("api_key", "")).strip_edges()
	if api_key == "":
		var notice := "[提示：当前未配置在线模型 API Key，已自动使用内置 GraphRAG 离线引擎作答]\n\n"
		response_received.emit(true, notice + fallback_text, {
			"provider": active_provider,
			"model": "offline_fallback",
			"mode": "fallback_no_key"
		})
		return

	var base_url := str(eff.get("base_url", "")).strip_edges().trim_suffix("/")
	var endpoint_path := str(eff.get("endpoint_path", "/chat/completions")).strip_edges()
	var model_name := str(eff.get("model", "")).strip_edges()
	var protocol := str(eff.get("protocol", "openai_chat"))
	var temperature := clampf(float(eff.get("temperature", 0.15)), 0.0, 1.5)
	var max_tokens := clampi(int(eff.get("max_tokens", 2400)), 256, 8192)

	if base_url == "" or model_name == "":
		var notice2 := "[提示：自定义接口 Base URL 或 Model Name 为空，已回退离线模式]\n\n"
		response_received.emit(true, notice2 + fallback_text, {
			"provider": active_provider,
			"model": "offline_fallback",
			"mode": "fallback_bad_config"
		})
		return

	var endpoint := base_url + endpoint_path
	var req_data := _build_http_payload(protocol, api_key, model_name, system_prompt, user_prompt, temperature, max_tokens)

	_pending_meta = {
		"provider": active_provider,
		"protocol": protocol,
		"model": model_name,
		"fallback_text": fallback_text
	}
	if _offline_transport_sim:
		_last_outbound = {"endpoint": endpoint, "payload": (req_data["payload"] as Dictionary).duplicate(true)}
	_busy = true
	var err: int = ERR_UNAVAILABLE if _offline_transport_sim else _http.request(endpoint, req_data["headers"], HTTPClient.METHOD_POST, JSON.stringify(req_data["payload"]))
	if err != OK:
		_busy = false
		response_received.emit(true, "[网络请求未能发出（错误码 %d），已自动回退内置 GraphRAG 离线模式]\n\n%s" % [err, fallback_text], {
			"provider": active_provider,
			"model": model_name,
			"mode": "fallback_request_err",
			"error_code": err
		})


func test_connection(cfg_override: Dictionary = {}) -> void:
	ensure_initialized()
	if _testing:
		connection_tested.emit(false, 0, 0, "正在测试连接中，请稍候……")
		return
	var vendor := str(cfg_override.get("vendor", user_config.get("vendor", active_provider)))
	var protocol := str(cfg_override.get("protocol", _preset_val(vendor, "protocol", "openai_chat")))
	var base_url := str(cfg_override.get("base_url", _preset_val(vendor, "base_url", ""))).strip_edges().trim_suffix("/")
	var endpoint_path := str(cfg_override.get("endpoint_path", _preset_val(vendor, "endpoint_path", "/chat/completions"))).strip_edges()
	var model_name := str(cfg_override.get("model", _preset_val(vendor, "model", ""))).strip_edges()
	var api_key := str(cfg_override.get("api_key", "")).strip_edges()

	if api_key == "":
		connection_tested.emit(false, 0, 0, "请先填入 API Key 再测试连接。")
		return
	if base_url == "" or model_name == "":
		connection_tested.emit(false, 0, 0, "请补全 Base URL 与 Model Name。")
		return

	var endpoint := base_url + endpoint_path
	var req_data := _build_http_payload(protocol, api_key, model_name, "你是连通性测试助手。", "请回复OK", 0.0, 16)
	_testing = true
	_test_start_msec = Time.get_ticks_msec()
	var err: int = ERR_UNAVAILABLE if _offline_transport_sim else _test_http.request(endpoint, req_data["headers"], HTTPClient.METHOD_POST, JSON.stringify(req_data["payload"]))
	if err != OK:
		_testing = false
		connection_tested.emit(false, 0, 0, "无法发起 HTTPS 请求（错误码 %d），请检查 Base URL 格式与本机网络。" % err)


func _on_test_completed(result: int, response_code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	_testing = false
	var latency := Time.get_ticks_msec() - _test_start_msec
	if result != HTTPRequest.RESULT_SUCCESS:
		connection_tested.emit(false, response_code, latency, "网络连接失败或超时（结果码 %d，耗时 %d ms），请检查代理/防火墙或域名。" % [result, latency])
		return
	if response_code >= 200 and response_code < 300:
		connection_tested.emit(true, response_code, latency, "✓ 连接成功！HTTP %d · 响应延迟 %d ms" % [response_code, latency])
	elif response_code == 401 or response_code == 403:
		connection_tested.emit(false, response_code, latency, "✗ HTTP %d 认证失败（延迟 %d ms）：请检查 API Key 是否有效或额度是否充足。" % [response_code, latency])
	elif response_code == 404:
		connection_tested.emit(false, response_code, latency, "✗ HTTP 404 接口路径不存在（延迟 %d ms）：请核对 Base URL 或 Model Name。" % latency)
	else:
		connection_tested.emit(false, response_code, latency, "✗ 接口返回 HTTP %d（延迟 %d ms），请核对模型名与服务状态。" % [response_code, latency])


func _build_http_payload(protocol: String, api_key: String, model_name: String, system_prompt: String, user_prompt: String, temperature: float, max_tokens: int) -> Dictionary:
	var headers := PackedStringArray(["Content-Type: application/json"])
	var payload: Dictionary = {}
	if protocol == "anthropic_messages":
		headers.append("x-api-key: " + api_key)
		headers.append("anthropic-version: 2023-06-01")
		payload = {
			"model": model_name,
			"max_tokens": max_tokens,
			"temperature": temperature,
			"system": system_prompt,
			"messages": [{"role": "user", "content": user_prompt}]
		}
	else:
		headers.append("Authorization: Bearer " + api_key)
		payload = {
			"model": model_name,
			"max_tokens": max_tokens,
			"temperature": temperature,
			"messages": [
				{"role": "system", "content": system_prompt},
				{"role": "user", "content": user_prompt}
			]
		}
	return {"headers": headers, "payload": payload}


func _on_request_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	_busy = false
	var fallback: String = str(_pending_meta.get("fallback_text", ""))
	var protocol: String = str(_pending_meta.get("protocol", "openai_chat"))
	var out_meta := {
		"provider": _pending_meta.get("provider", active_provider),
		"model": _pending_meta.get("model", ""),
		"http_status": response_code,
		"result_code": result
	}

	if result != HTTPRequest.RESULT_SUCCESS or response_code < 200 or response_code >= 300:
		out_meta["mode"] = "fallback_http_error"
		var reason := "网络连接失败/超时" if result != HTTPRequest.RESULT_SUCCESS else ("HTTP %d" % response_code)
		if response_code == 401 or response_code == 403:
			reason += "（认证失败，请核对 API Key）"
		var msg := "[远端模型返回 %s，已自动无缝回退内置 GraphRAG 离线引擎作答]\n\n%s" % [reason, fallback]
		response_received.emit(true, msg, out_meta)
		return

	var body_str := body.get_string_from_utf8()
	var parsed = _parse_json_silently(body_str)
	if not (parsed is Dictionary):
		out_meta["mode"] = "fallback_parse_error"
		response_received.emit(true, fallback, out_meta)
		return

	var answer := _parse_answer_text(protocol, parsed)

	if answer == "":
		out_meta["mode"] = "fallback_empty_answer"
		response_received.emit(true, fallback, out_meta)
		return

	out_meta["mode"] = "live_llm_api"
	response_received.emit(true, answer, out_meta)


## 纯函数：按协议从已解析 JSON 提取回答文本（传输层与离线测试共用，行为与原内联逻辑一致）
static func _parse_json_silently(raw: String) -> Variant:
	# 解析失败时不让引擎将配置或服务器返回的原始片段写入日志。
	var parser := JSON.new()
	if parser.parse(raw) != OK:
		return null
	return parser.data


static func _parse_answer_text(protocol: String, parsed: Variant) -> String:
	if not (parsed is Dictionary):
		return ""
	var answer := ""
	if protocol == "anthropic_messages":
		var content: Variant = (parsed as Dictionary).get("content", [])
		if content is Array:
			var parts := PackedStringArray()
			for blk: Variant in content:
				if blk is Dictionary and str((blk as Dictionary).get("type", "")) == "text":
					parts.append(str((blk as Dictionary).get("text", "")))
			answer = "\n".join(parts).strip_edges()
	else:
		var choices: Variant = (parsed as Dictionary).get("choices", [])
		if choices is Array and not (choices as Array).is_empty():
			var choice: Variant = (choices as Array)[0]
			if choice is Dictionary:
				var msg_obj: Variant = (choice as Dictionary).get("message", {})
				if msg_obj is Dictionary:
					answer = str((msg_obj as Dictionary).get("content", "")).strip_edges()
	return answer


func _get_effective_settings(vendor_name: String) -> Dictionary:
	# 1. 若有用户本地配置且厂商匹配
	if not user_config.is_empty() and str(user_config.get("vendor", "")) == vendor_name:
		var key := _runtime_ephemeral_key if _runtime_ephemeral_key != "" else str(user_config.get("api_key", "")).strip_edges()
		if key == "":
			key = _resolve_env_key_for_provider(vendor_name)
		return {
			"protocol": str(user_config.get("protocol", _preset_val(vendor_name, "protocol", "openai_chat"))),
			"base_url": str(user_config.get("base_url", _preset_val(vendor_name, "base_url", ""))),
			"endpoint_path": str(user_config.get("endpoint_path", _preset_val(vendor_name, "endpoint_path", "/chat/completions"))),
			"model": str(user_config.get("model", _preset_val(vendor_name, "model", ""))),
			"api_key": key,
			"temperature": float(user_config.get("temperature", 0.15)),
			"max_tokens": int(user_config.get("max_tokens", 2400))
		}
	# 2. 回退预设 + llm_config.example.json + 环境变量
	var pcfg: Dictionary = provider_configs.get(vendor_name, {})
	var base_url := str(_preset_val(vendor_name, "base_url", pcfg.get("default_base_url", "")))
	var url_env := str(pcfg.get("base_url_env", ""))
	if url_env != "" and OS.get_environment(url_env).strip_edges() != "":
		base_url = OS.get_environment(url_env).strip_edges()
	var model_name := str(_preset_val(vendor_name, "model", pcfg.get("default_model", "")))
	var model_env := str(pcfg.get("model_env", ""))
	if model_env != "" and OS.get_environment(model_env).strip_edges() != "":
		model_name = OS.get_environment(model_env).strip_edges()
	return {
		"protocol": str(_preset_val(vendor_name, "protocol", pcfg.get("protocol", "openai_chat"))),
		"base_url": base_url,
		"endpoint_path": str(_preset_val(vendor_name, "endpoint_path", pcfg.get("endpoint_path", "/chat/completions"))),
		"model": model_name,
		"api_key": _runtime_ephemeral_key if _runtime_ephemeral_key != "" else _resolve_env_key_for_provider(vendor_name),
		"temperature": float(pcfg.get("temperature", 0.15)),
		"max_tokens": int(pcfg.get("max_tokens", 2400))
	}


func _resolve_env_key_for_provider(vendor_name: String) -> String:
	if not _env_credentials_enabled:
		return ""
	var preset: Dictionary = VENDOR_PRESETS.get(vendor_name, {})
	var pcfg: Dictionary = provider_configs.get(vendor_name, {})
	for env_key in [str(preset.get("api_key_env", "")), str(preset.get("fallback_api_key_env", "")), str(pcfg.get("api_key_env", "")), str(pcfg.get("fallback_api_key_env", "")), "YFS_LLM_API_KEY"]:
		if env_key != "":
			var val := OS.get_environment(env_key).strip_edges()
			if val != "":
				return val
	return ""


func _preset_val(vendor: String, key: String, fallback: Variant) -> Variant:
	var p: Dictionary = VENDOR_PRESETS.get(vendor, {})
	return p.get(key, fallback)
