@tool
extends EditorScript
## Diagnóstico de las texturas de la casa. En Godot: abrí este archivo en el editor de scripts y elegí
## Archivo > Ejecutar (Ctrl+Mayús+X). Escribe el informe en diagnostico_texturas.txt, en la carpeta del proyecto.


func _run() -> void:
	var report: String = load("res://tools/diagnostico_core.gd").build_report()
	var file := FileAccess.open("res://diagnostico_texturas.txt", FileAccess.WRITE)
	file.store_string(report)
	file.close()
	print(report)
	print("Informe guardado en: ", ProjectSettings.globalize_path("res://diagnostico_texturas.txt"))
