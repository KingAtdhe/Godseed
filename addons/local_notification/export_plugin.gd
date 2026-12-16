@tool
extends EditorPlugin
## Adds the LocalNotification Android library to Gradle builds. The library is built from ./android by
## tools/build_notification_plugin.sh into ./bin (not committed). Without it, or without the Gradle build, the
## export works as before and Notify finds no singleton, so nothing is shown.

const AAR := "local_notification/bin/LocalNotification.aar"   # relative to res://addons
var _export: AndroidExport


func _enter_tree() -> void:
	_export = AndroidExport.new()
	add_export_plugin(_export)


func _exit_tree() -> void:
	remove_export_plugin(_export)
	_export = null


class AndroidExport extends EditorExportPlugin:
	func _get_name() -> String:
		return "LocalNotification"

	func _supports_platform(platform: EditorExportPlatform) -> bool:
		return platform is EditorExportPlatformAndroid

	func _get_android_libraries(_platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
		if not FileAccess.file_exists("res://addons/" + AAR):
			push_warning("LocalNotification.aar is not built: this APK will show no notifications.")
			return PackedStringArray()
		return PackedStringArray([AAR])
