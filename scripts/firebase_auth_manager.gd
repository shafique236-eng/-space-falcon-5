extends Node
# Firebase Authentication gate for Space Falcon 5.
# Phone OTP is intentionally unsupported. Google/Facebook OAuth credentials must
# be supplied by a native Android sign-in bridge before Firebase token exchange.

signal signed_in(firebase_uid: String, id_token: String)
signal sign_in_failed(message: String)
signal provider_sign_in_requested(provider: String)

const FIREBASE_API_KEY := "REPLACE_WITH_FIREBASE_WEB_API_KEY"
const FIREBASE_AUTH_URL := "https://identitytoolkit.googleapis.com/v1/accounts:signInWithIdp"
const FIREBASE_REFRESH_URL := "https://securetoken.googleapis.com/v1/token"
const SESSION_PATH := "user://firebase_session.json"

var auth_layer: CanvasLayer
var status_label: Label
var google_button: Button
var facebook_button: Button
var auth_request: HTTPRequest
var refresh_request: HTTPRequest
var current_provider := ""
var firebase_uid := ""
var firebase_id_token := ""
var refresh_token := ""
var _provider_credential_pending := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true
	_build_login_gate()
	if _load_saved_session():
		_refresh_session()
	else:
		_show_gate()

func _build_login_gate() -> void:
	auth_layer = CanvasLayer.new()
	auth_layer.layer = 90
	auth_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(auth_layer)

	var shade := ColorRect.new()
	shade.color = Color(0.015, 0.025, 0.06, 0.98)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	auth_layer.add_child(shade)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.position = Vector2(-250, -170)
	panel.size = Vector2(500, 340)
	auth_layer.add_child(panel)

	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 18)
	panel.add_child(layout)

	var title := Label.new()
	title.text = "SPACE FALCON 5"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 30)
	layout.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "Sign in to continue"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", 20)
	layout.add_child(subtitle)

	google_button = Button.new()
	google_button.text = "CONTINUE WITH GOOGLE"
	google_button.custom_minimum_size = Vector2(0, 58)
	google_button.pressed.connect(_request_provider_sign_in.bind("google.com"))
	layout.add_child(google_button)

	facebook_button = Button.new()
	facebook_button.text = "CONTINUE WITH FACEBOOK"
	facebook_button.custom_minimum_size = Vector2(0, 58)
	facebook_button.pressed.connect(_request_provider_sign_in.bind("facebook.com"))
	layout.add_child(facebook_button)

	status_label = Label.new()
	status_label.text = "Choose Google or Facebook. Phone OTP and guest play are disabled."
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	layout.add_child(status_label)

func _show_gate() -> void:
	if auth_layer:
		auth_layer.visible = true
	get_tree().paused = true

func _request_provider_sign_in(provider: String) -> void:
	if FIREBASE_API_KEY == "REPLACE_WITH_FIREBASE_WEB_API_KEY":
		_set_status("Firebase API key is not configured yet. Add the Firebase project configuration to enable sign-in.")
		return
	current_provider = provider
	_provider_credential_pending = true
	_set_status("Opening secure " + ("Google" if provider == "google.com" else "Facebook") + " sign-in...")
	# The Android native provider SDK must return an OAuth ID/access token.
	# Never collect provider passwords inside the game.
	emit_signal("provider_sign_in_requested", provider)

# Called by the Android Google/Facebook sign-in bridge after successful OAuth.
# id_token is preferred; access_token may be used when provider SDK only returns it.
func complete_provider_sign_in(provider: String, id_token: String, access_token: String = "") -> void:
	if provider not in ["google.com", "facebook.com"]:
		_set_status("Unsupported sign-in provider.")
		return
	if id_token.is_empty() and access_token.is_empty():
		_set_status("The provider did not return a valid sign-in token.")
		return
	current_provider = provider
	_provider_credential_pending = false
	_firebase_sign_in_with_provider(id_token, access_token)

func _firebase_sign_in_with_provider(id_token: String, access_token: String) -> void:
	var request := HTTPRequest.new()
	request.timeout = 20.0
	request.request_completed.connect(_on_firebase_sign_in_completed.bind(request))
	add_child(request)
	var post_body := {
		"postBody": ("id_token=" + id_token.uri_encode() if not id_token.is_empty() else "access_token=" + access_token.uri_encode()) + "&providerId=" + current_provider.uri_encode(),
		"requestUri": "https://space-falcon-5.invalid/",
		"returnIdpCredential": true,
		"returnSecureToken": true
	}
	var error := request.request(FIREBASE_AUTH_URL + "?key=" + FIREBASE_API_KEY, ["Content-Type: application/json"], HTTPClient.METHOD_POST, JSON.stringify(post_body))
	if error != OK:
		request.queue_free()
		_set_status("Could not connect to Firebase Authentication.")
		emit_signal("sign_in_failed", "Firebase request could not start.")

func _on_firebase_sign_in_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray, request: HTTPRequest) -> void:
	request.queue_free()
	if result != HTTPRequest.RESULT_SUCCESS or response_code != 200:
		_set_status("Sign-in failed. Please try again.")
		emit_signal("sign_in_failed", "Firebase rejected the provider sign-in.")
		return
	var parsed = JSON.parse_string(body.get_string_from_utf8())
	if not parsed is Dictionary or not parsed.has("localId") or not parsed.has("idToken"):
		_set_status("Firebase returned an incomplete sign-in response.")
		return
	firebase_uid = str(parsed["localId"])
	firebase_id_token = str(parsed["idToken"])
	refresh_token = str(parsed.get("refreshToken", ""))
	_save_session()
	_finish_sign_in()

func _load_saved_session() -> bool:
	if not FileAccess.file_exists(SESSION_PATH):
		return false
	var file := FileAccess.open(SESSION_PATH, FileAccess.READ)
	if file == null:
		return false
	var parsed = JSON.parse_string(file.get_as_text())
	file.close()
	if not parsed is Dictionary:
		return false
	firebase_uid = str(parsed.get("uid", ""))
	firebase_id_token = str(parsed.get("id_token", ""))
	refresh_token = str(parsed.get("refresh_token", ""))
	return not refresh_token.is_empty()

func _save_session() -> void:
	var file := FileAccess.open(SESSION_PATH, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify({"uid": firebase_uid, "id_token": firebase_id_token, "refresh_token": refresh_token}))
		file.close()

func _refresh_session() -> void:
	if refresh_token.is_empty():
		_show_gate()
		return
	refresh_request = HTTPRequest.new()
	refresh_request.timeout = 20.0
	refresh_request.request_completed.connect(_on_refresh_completed)
	add_child(refresh_request)
	var body := {"grant_type": "refresh_token", "refresh_token": refresh_token}
	var error := refresh_request.request(FIREBASE_REFRESH_URL + "?key=" + FIREBASE_API_KEY, ["Content-Type: application/x-www-form-urlencoded"], HTTPClient.METHOD_POST, "grant_type=refresh_token&refresh_token=" + refresh_token.uri_encode())
	if error != OK:
		refresh_request.queue_free()
		refresh_request = null
		_show_gate()

func _on_refresh_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if refresh_request:
		refresh_request.queue_free()
		refresh_request = null
	if result != HTTPRequest.RESULT_SUCCESS or response_code != 200:
		_clear_session()
		_show_gate()
		return
	var parsed = JSON.parse_string(body.get_string_from_utf8())
	if not parsed is Dictionary:
		_clear_session()
		_show_gate()
		return
	firebase_id_token = str(parsed.get("id_token", ""))
	refresh_token = str(parsed.get("refresh_token", refresh_token))
	firebase_uid = str(parsed.get("user_id", firebase_uid))
	_save_session()
	_finish_sign_in()

func _finish_sign_in() -> void:
	if auth_layer:
		auth_layer.visible = false
	get_tree().paused = false
	emit_signal("signed_in", firebase_uid, firebase_id_token)

func _clear_session() -> void:
	firebase_uid = ""
	firebase_id_token = ""
	refresh_token = ""
	if FileAccess.file_exists(SESSION_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SESSION_PATH))

func sign_out() -> void:
	_clear_session()
	_show_gate()

func _set_status(message: String) -> void:
	if status_label:
		status_label.text = message
