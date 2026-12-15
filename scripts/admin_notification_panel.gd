extends Node
# Hidden admin broadcast console. Server-side Firebase UID allowlisting is the
# authorization boundary; hiding this UI is not a security control.

const BROADCAST_URL := "https://space-falcon-5-network-prototype.onrender.com/admin/notifications/broadcast"

var layer: CanvasLayer
var panel: PanelContainer
var title_input: LineEdit
var body_input: TextEdit
var status_label: Label
var send_button: Button
var request: HTTPRequest

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F8:
		panel.visible = not panel.visible
		get_viewport().set_input_as_handled()

func _build_ui() -> void:
	layer = CanvasLayer.new()
	layer.layer = 110
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)
	var toggle_button := Button.new()
	toggle_button.text = "ADMIN"
	toggle_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	toggle_button.position = Vector2(-112, 18)
	toggle_button.size = Vector2(92, 42)
	toggle_button.pressed.connect(func(): panel.visible = not panel.visible)
	layer.add_child(toggle_button)
	panel = PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.position = Vector2(-250, -210)
	panel.size = Vector2(500, 420)
	panel.visible = false
	layer.add_child(panel)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 12)
	panel.add_child(layout)
	var heading := Label.new()
	heading.text = "SPACE FALCON 5 — ADMIN BROADCAST"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layout.add_child(heading)
	title_input = LineEdit.new()
	title_input.placeholder_text = "Notification title (max 100 characters)"
	title_input.max_length = 100
	layout.add_child(title_input)
	body_input = TextEdit.new()
	body_input.custom_minimum_size = Vector2(0, 130)
	body_input.placeholder_text = "Message for all players (max 500 characters)"
	layout.add_child(body_input)
	status_label = Label.new()
	status_label.text = "F8 toggles this panel. Server checks admin UID permissions."
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	layout.add_child(status_label)
	var buttons := HBoxContainer.new()
	layout.add_child(buttons)
	send_button = Button.new()
	send_button.text = "SEND TO ALL PLAYERS"
	send_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	send_button.pressed.connect(_send_broadcast)
	buttons.add_child(send_button)
	var close_button := Button.new()
	close_button.text = "CLOSE"
	close_button.pressed.connect(func(): panel.visible = false)
	buttons.add_child(close_button)

func _send_broadcast() -> void:
	var title := title_input.text.strip_edges()
	var message := body_input.text.strip_edges()
	if title.is_empty() or title.length() > 100 or message.is_empty() or message.length() > 500:
		status_label.text = "Enter a title (1–100) and message (1–500 characters)."
		return
	if not is_instance_valid(AuthManager) or AuthManager.firebase_id_token.is_empty():
		status_label.text = "Sign in first. A valid Firebase session is required."
		return
	if request:
		request.queue_free()
	request = HTTPRequest.new()
	request.timeout = 20.0
	request.request_completed.connect(_on_broadcast_completed)
	add_child(request)
	send_button.disabled = true
	status_label.text = "Sending notification..."
	var headers := PackedStringArray([
		"Content-Type: application/json",
		"Authorization: Bearer " + AuthManager.firebase_id_token
	])
	var payload := JSON.stringify({"title": title, "body": message})
	var err := request.request(BROADCAST_URL, headers, HTTPClient.METHOD_POST, payload)
	if err != OK:
		send_button.disabled = false
		status_label.text = "Could not start request: " + str(err)

func _on_broadcast_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	send_button.disabled = false
	if request:
		request.queue_free()
		request = null
	if result != HTTPRequest.RESULT_SUCCESS:
		status_label.text = "Network error. Check server deployment."
		return
	var parsed = JSON.parse_string(body.get_string_from_utf8())
	if response_code == 200 and parsed is Dictionary and parsed.get("ok", false):
		status_label.text = "Notification sent to all_players."
		body_input.text = ""
	else:
		var error_message := "Broadcast failed (HTTP " + str(response_code) + ")."
		if parsed is Dictionary:
			error_message = str(parsed.get("error", error_message))
		status_label.text = error_message
