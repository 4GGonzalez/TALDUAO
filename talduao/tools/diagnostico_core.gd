extends RefCounted
## Arma el informe de diagnóstico de las texturas de la casa (lo usan diagnostico_texturas.gd, desde el editor,
## y diagnostico_cli.gd, desde la consola). No cambia nada del proyecto: solo lee y escribe el informe.

const FOLDER := "res://assets/models/"
const GLB := "casa_abandonada_lite.glb"
const GLB_MD5 := "13aaa1654bf8c55df6f281c8ebdcfc67"
## Texturas que usa el juego para la casa (assets/textures/casa). Archivo -> MD5 correcto (los mismos del repo).
const TEXTURE_FOLDER := "res://assets/textures/casa/"
const TEXTURES := {
	"T_Casa.jpg": "a9b861daa77f4f4ec7eda9b92f0629ef",
	"T_Puerta.jpg": "764c34775bcf27b63bab4c247f41153c",
	"T_Techo.jpg": "c4a4f1e3f82afd4c4196500e8d0dc692",
	"roca1_musgo.jpg": "1977be4ec84fc6a74cacc492c897a77a",
	"roca1_normal.jpg": "d252458ac980ddb8c02b69b92ee99d8b",
	"roca2_diffuse.jpg": "e09f1ede376a80215407c1c877a9aa05",
	"roca2_normal.jpg": "edbfe9a215796184df5bda48b09c05a3",
	"roca4_musgo.jpg": "c8a4146d911e402884c8492c8f393477",
	"roca4_normal.jpg": "dc6cb1b8cc386c706ddaedec9ee0e07e",
}
## Texturas de las rocas sueltas (se ven bien en tu juego): sirven para comparar. Solo se prueba que carguen.
const REFERENCE := ["roca0_roca0_diffuse.png", "roca1_roca1_musgo.png", "roca2_roca2_diffuse.png"]


static func build_report() -> String:
	var out: Array[String] = []
	out.append("=== Diagnóstico de texturas de la casa - TalduAO ===")
	out.append("Fecha: " + Time.get_datetime_string_from_system())
	out.append("Godot: " + str(Engine.get_version_info().string))
	out.append("Sistema: %s | Renderizador: %s" % [OS.get_name(), ProjectSettings.get_setting("rendering/renderer/rendering_method")])
	out.append("Carpeta del proyecto: " + ProjectSettings.globalize_path("res://"))
	out.append("Versión del juego (project.godot): " + str(ProjectSettings.get_setting("application/config/version")))
	var cabin_source := FileAccess.get_file_as_string("res://scripts/map/cabin.gd")
	out.append("cabin.gd tiene la lectura directa de JPG (v2.12.3): " + ("SÍ" if cabin_source.contains("static func _texture") else "NO (falta aplicar el zip v2.12.3)"))
	out.append("cabin.gd tiene apply_textures (v2.12.2): " + ("SÍ" if cabin_source.contains("static func apply_textures") else "NO"))
	out.append("")
	var problems: Array[String] = []

	out.append("--- Modelo ---")
	_model(out, problems)
	out.append("")

	out.append("--- Texturas de la casa (%d archivos en assets/textures/casa) ---" % TEXTURES.size())
	for file_name: String in TEXTURES:
		_texture(out, problems, TEXTURE_FOLDER, file_name, TEXTURES[file_name])
	out.append("")

	out.append("--- Texturas de referencia (rocas sueltas) ---")
	for file_name: String in REFERENCE:
		_texture(out, problems, FOLDER, file_name, "")
	out.append("")

	out.append("--- Copias de la casa en otras carpetas del proyecto ---")
	var copies: Array[String] = []
	_find("res://", "casa_abandonada_lite", copies)
	for path in copies:
		if not path.begins_with(FOLDER):
			out.append("  OTRA CARPETA: " + path)
	if copies.filter(func(p: String) -> bool: return not p.begins_with(FOLDER)).is_empty():
		out.append("  ninguna")
	out.append("")

	out.append("--- Caché de importación (.godot/imported) ---")
	var cache := DirAccess.open("res://.godot/imported")
	var found := 0
	if cache != null:
		for cache_name in cache.get_files():
			if cache_name.begins_with("casa_abandonada_lite"):
				out.append("  %s (%d bytes)" % [cache_name, _size("res://.godot/imported/" + cache_name)])
				found += 1
	out.append("  %d archivos" % found if found > 0 else "  (vacía: Godot todavía no importó la casa)")
	out.append("")

	out.append("--- Materiales del modelo ya importado ---")
	var scene := load(FOLDER + GLB) as PackedScene
	if scene == null:
		out.append("  no se pudo cargar el modelo")
		problems.append("el modelo %s no carga" % GLB)
	else:
		var instance := scene.instantiate()
		var seen := {}
		for node in instance.find_children("*", "MeshInstance3D", true, false):
			var mesh := (node as MeshInstance3D).mesh
			for surface in mesh.get_surface_count():
				var material := mesh.surface_get_material(surface) as BaseMaterial3D
				if material == null:
					continue
				var key := material.resource_name
				if seen.has(key):
					continue
				seen[key] = true
				var texture := material.albedo_texture
				out.append("  %s: textura de color = %s" % [key, "SIN TEXTURA" if texture == null else texture.resource_path])
				if texture == null:
					problems.append("el material %s quedó sin textura en el modelo importado" % key)
		instance.free()
	out.append("")

	out.append("=== RESUMEN ===")
	if problems.is_empty():
		out.append("No se encontraron problemas en los archivos. Si la casa sigue blanca, pasá este informe igual.")
	else:
		out.append("Problemas encontrados: %d" % problems.size())
		for problem in problems:
			out.append(" * " + problem)
	return "\n".join(out)


static func _model(out: Array[String], problems: Array[String]) -> void:
	var path := FOLDER + GLB
	if not FileAccess.file_exists(path):
		out.append("  %s: NO EXISTE" % GLB)
		problems.append("falta %s" % GLB)
		return
	var md5 := FileAccess.get_md5(path)
	out.append("  %s: %d bytes, MD5 %s" % [GLB, _size(path), "IGUAL al del repo" if md5 == GLB_MD5 else "DISTINTO (%s): el modelo no es el del repo" % md5])
	if md5 != GLB_MD5:
		problems.append("%s no es el mismo archivo que el del repo" % GLB)
	var import_text := FileAccess.get_file_as_string(path + ".import")
	for line in import_text.split("\n"):
		if line.begins_with("valid=") or line.begins_with("gltf/embedded_image_handling") or line.begins_with("path="):
			out.append("  .import: " + line)


static func _texture(out: Array[String], problems: Array[String], folder: String, file_name: String, expected_md5: String) -> void:
	var path := folder + file_name
	var lines: Array[String] = []
	var verdict: Array[String] = []
	if not FileAccess.file_exists(path):
		out.append("  %s: NO EXISTE" % file_name)
		if expected_md5 != "":
			problems.append("falta el archivo %s" % file_name)
		return
	var bytes := FileAccess.get_file_as_bytes(path)
	var md5 := FileAccess.get_md5(path)
	lines.append("%d bytes, empieza con %s, termina con %s" % [bytes.size(), bytes.slice(0, 4).hex_encode(), bytes.slice(bytes.size() - 2).hex_encode()])
	if expected_md5 != "":
		if md5 == expected_md5:
			lines.append("MD5 igual al del repo")
		else:
			lines.append("MD5 DISTINTO: archivo dañado o cortado")
			verdict.append("archivo dañado")
	if bytes.size() > 4 and bytes[0] == 0xFF and bytes[1] == 0xD8 and _has_bad_icc(bytes):
		lines.append("trae un perfil de color ICC mal numerado (causa conocida de 'Parse error' en Godot 4.7)")
		verdict.append("perfil ICC dañado")
	# Lectura del archivo sin pasar por la importación de Godot.
	var image := Image.new()
	var error := OK
	if file_name.ends_with(".jpg"):
		error = image.load_jpg_from_buffer(bytes)
	else:
		error = image.load_png_from_buffer(bytes)
	if error == OK and not image.is_empty():
		lines.append("decodifica bien (%dx%d)" % [image.get_width(), image.get_height()])
	else:
		lines.append("NO DECODIFICA (%s)" % error_string(error))
		verdict.append("la imagen no se puede leer")
	# Importación de Godot.
	var import_path := path + ".import"
	if not FileAccess.file_exists(import_path):
		lines.append("sin archivo .import (Godot no la importó)")
		verdict.append("sin .import")
	else:
		var import_text := FileAccess.get_file_as_string(import_path)
		var valid := "valid=false" not in import_text
		var dest := ""
		for line in import_text.split("\n"):
			if line.begins_with("path="):
				dest = line.trim_prefix("path=").trim_prefix("\"").trim_suffix("\"")
		lines.append(".import: %s, caché %s" % ["válido" if valid else "INVÁLIDO (valid=false)", "existe" if dest != "" and FileAccess.file_exists(dest) else "NO EXISTE"])
		if not valid:
			verdict.append(".import inválido (hay que borrarlo)")
		elif dest == "" or not FileAccess.file_exists(dest):
			verdict.append("falta el archivo importado en .godot/imported")
	var loaded := load(path) as Texture2D
	lines.append("load(): " + ("OK" if loaded != null else "FALLA"))
	if loaded == null:
		verdict.append("Godot no la puede cargar")
	out.append("  %s:" % file_name)
	for line in lines:
		out.append("      " + line)
	if verdict.is_empty():
		out.append("      => OK")
	else:
		out.append("      => PROBLEMA: " + ", ".join(verdict))
		if expected_md5 != "":
			problems.append("%s: %s" % [file_name, ", ".join(verdict)])


static func _size(path: String) -> int:
	var file := FileAccess.open(path, FileAccess.READ)
	return 0 if file == null else file.get_length()


static func _find(folder: String, text: String, found: Array[String]) -> void:
	var dir := DirAccess.open(folder)
	if dir == null:
		return
	for sub in dir.get_directories():
		if not sub.begins_with("."):
			_find(folder.path_join(sub), text, found)
	for file_name in dir.get_files():
		if file_name.contains(text):
			found.append(folder.path_join(file_name))


## Un JPG con un bloque ICC_PROFILE cuyo número de orden es 0 (debe empezar en 1): Godot 4.7 no lo puede leer.
static func _has_bad_icc(bytes: PackedByteArray) -> bool:
	var at := 2
	while at + 4 < bytes.size() and bytes[at] == 0xFF:
		var marker := bytes[at + 1]
		if marker == 0xDA:
			return false
		var length := (bytes[at + 2] << 8) | bytes[at + 3]
		if marker == 0xE2 and bytes.slice(at + 4, at + 15).get_string_from_ascii() == "ICC_PROFILE":
			return bytes[at + 16] == 0
		at += 2 + length
	return false
