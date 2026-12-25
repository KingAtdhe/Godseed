@tool
extends EditorPlugin
## Adds the PlayStore Android library to Gradle builds. The library is built from ./android by tools/build_android_plugins.sh
## into ./bin (not committed). Without it the export works as before and Store finds no singleton: a debug build then sells in
## test mode, a release build keeps the shop's offers shut.

const AAR := "play_store/bin/PlayStore.aar"   # relative to res://addons
const BILLING := "com.android.billingclient:billing:8.0.0"   # the same as in android/build.gradle
var _export: AndroidExport


func _enter_tree() -> void:
	_export = AndroidExport.new()
	add_export_plugin(_export)


func _exit_tree() -> void:
	remove_export_plugin(_export)
	_export = null


class AndroidExport extends EditorExportPlugin:
	func _get_name() -> String:
		return "PlayStore"

	func _supports_platform(platform: EditorExportPlatform) -> bool:
		return platform is EditorExportPlatformAndroid and FileAccess.file_exists("res://addons/" + AAR)

	func _get_android_libraries(_platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
		return PackedStringArray([AAR])

	func _get_android_dependencies(_platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
		return PackedStringArray([BILLING])
