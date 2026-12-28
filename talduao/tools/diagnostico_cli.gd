extends SceneTree
## Lo mismo desde la consola: godot --headless --path . --script res://tools/diagnostico_cli.gd


func _initialize() -> void:
	var report: String = load("res://tools/diagnostico_core.gd").build_report()
	var file := FileAccess.open("res://diagnostico_texturas.txt", FileAccess.WRITE)
	file.store_string(report)
	file.close()
	print(report)
	quit()
