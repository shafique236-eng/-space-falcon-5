extends Node
# Mandatory online update gate for Space Falcon 5.
# Binary APK installation still requires Android's package-installer confirmation.
# Live JSON content is downloaded separately and cached for game systems to consume.

signal live_content_updated(content: Dictionary)

var current_version_code := 1
const MANIFEST_URL := "https://raw.githubusercontent.com/shafique236-eng/-space-falcon-5/main/update/manifest.json"
const LIVE_CONTENT_PATH := "user://live_content.json"

var manifest_request: HTTPRequest
var content_request: HTTPRequest
var update_overlay: CanvasLayer
var status_label: Label
var update_required := false
var _update_url_opened := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	current_version_code = int(ProjectSettings.get_setting("application/config/version_code", 1))
	_build_overlay()
	_set_overlay_visible(false)
	_start_manifest_check()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED and not update_required:
		_start_manifest_check()

func _build_overlay() -> void:
	update_overlay = CanvasLayer.new()
	update_overlay.layer = 100
	update_overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(update_overlay)

	var shade := ColorRect.new()
	shade.color = Color(0.015, 0.025, 0.06, 0.97)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	update_overlay.add_child(shade)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.position = Vector2(-260, -105)
	panel.size = Vector2(520, 210)
	update_overlay.add_child(panel)

	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 18)
	panel.add_child(layout)

	var heading := Label.new()
	heading.text = "SPACE FALCON 5 UPDATE"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", 25)
	layout.add_child(heading)

	status_label = Label.new()
	status_label.text = "Checking for updates..."
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_label.add_theme_font_size_override("font_size", 18)
	layout.add_child(status_label)

func _set_overlay_visible(visible: bool) -> void:
	if update_overlay:
		update_overlay.visible = visible

func _start_manifest_check() -> void:
	manifest_request = HTTPRequest.new()
	manifest_request.timeout = 12.0
	manifest_request.request_completed.connect(_on_manifest_completed)
	add_child(manifest_request)
	var error := manifest_request.request(MANIFEST_URL, ["Cache-Control: no-cache"])
	if error != OK:
		_on_check_unavailable()

func _on_manifest_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if manifest_request:
		manifest_request.queue_free()
		manifest_request = null
	if result != HTTPRequest.RESULT_SUCCESS or response_code != 200:
		_on_check_unavailable()
		return

	var parsed = JSON.parse_string(body.get_string_from_utf8())
	if not parsed is Dictionary:
		_on_check_unavailable()
		return

	var remote_version := int(parsed.get("version_code", CURRENT_VERSION_CODE))
	var minimum_version := int(parsed.get("minimum_supported_version_code", 1))
	var content_version := int(parsed.get("content_version", 1))

	if content_version > _get_cached_content_version() and str(parsed.get("content_url", "")).begins_with("https://"):
		_download_live_content(str(parsed["content_url"]))

	if current_version_code < minimum_version or remote_version > current_version_code:
		_require_binary_update(str(parsed.get("apk_url", "")), str(parsed.get("version_name", "New version")))
	else:
		_set_overlay_visible(false)
		get_tree().paused = false

func _on_check_unavailable() -> void:
	# A failed update check must not brick the game for players temporarily offline.
	# Online-only matchmaking can separately require a successful server connection.
	_set_overlay_visible(false)
	get_tree().paused = false

func _require_binary_update(apk_url: String, version_name: String) -> void:
	update_required = true
	get_tree().paused = true
	_set_overlay_visible(true)
	if apk_url.begins_with("https://"):
		status_label.text = "Required update " + version_name + " found. Opening download now. Install it to continue."
		if not _update_url_opened:
			_update_url_opened = true
			OS.shell_open(apk_url)
	else:
		status_label.text = "Required update " + version_name + " found, but the APK download URL is not configured yet. The game is locked until the release is published."

func _download_live_content(content_url: String) -> void:
	content_request = HTTPRequest.new()
	content_request.timeout = 20.0
	content_request.request_completed.connect(_on_live_content_completed)
	add_child(content_request)
	var error := content_request.request(content_url, ["Cache-Control: no-cache"])
	if error != OK:
		content_request.queue_free()
		content_request = null

func _on_live_content_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or response_code != 200:
		return
	var parsed = JSON.parse_string(body.get_string_from_utf8())
	if not parsed is Dictionary:
		return
	var file := FileAccess.open(LIVE_CONTENT_PATH, FileAccess.WRITE)
	if file == null:
		return
	file.store_string(JSON.stringify(parsed))
	file.close()
	emit_signal("live_content_updated", parsed)

func _get_cached_content_version() -> int:
	if not FileAccess.file_exists(LIVE_CONTENT_PATH):
		return 0
	var file := FileAccess.open(LIVE_CONTENT_PATH, FileAccess.READ)
	if file == null:
		return 0
	var parsed = JSON.parse_string(file.get_as_text())
	file.close()
	if parsed is Dictionary:
		return int(parsed.get("content_version", 0))
	return 0
