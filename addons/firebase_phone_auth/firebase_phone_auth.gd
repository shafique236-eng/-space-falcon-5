@tool
extends EditorPlugin

const PLUGIN_NAME := "FirebasePhoneAuth"

var _export_plugin: AndroidExportPlugin

func _enter_tree() -> void:
    _export_plugin = AndroidExportPlugin.new()
    add_export_plugin(_export_plugin)

func _exit_tree() -> void:
    if _export_plugin != null:
        remove_export_plugin(_export_plugin)
        _export_plugin = null

class AndroidExportPlugin extends EditorExportPlugin:
    func _supports_platform(platform: EditorExportPlatform) -> bool:
        return platform is EditorExportPlatformAndroid

    func _get_android_libraries(platform: EditorExportPlatform, debug: bool) -> PackedStringArray:
        var build_type := "debug" if debug else "release"
        return PackedStringArray([
            "res://addons/firebase_phone_auth/bin/%s/FirebasePhoneAuth-%s.aar" % [build_type, build_type]
        ])

    func _get_android_dependencies(platform: EditorExportPlatform, debug: bool) -> PackedStringArray:
        return PackedStringArray([
            "com.google.firebase:firebase-auth:23.1.0"
        ])

    func _get_name() -> String:
        return PLUGIN_NAME
