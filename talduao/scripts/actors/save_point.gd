class_name SavePoint
extends Node3D
## Punto de guardado fijo en el mapa. El jugador lo activa con un clic estando cerca;
## al morir revive en el último que activó. Por ahora solo existe la temática "santuario".

## Temáticas: nombre del verbo, mensaje por omisión y color de la luz al activarse.
const THEMES := {
	"santuario": {"message": "Has rezado en el santuario", "glow": Color("ffe08a")},
}

var id := ""
var display_name := "Santuario"
var theme := "santuario"
var message := ""
var cell := Vector2i.ZERO
var active := false
var _crystal_material := StandardMaterial3D.new()
var _light := OmniLight3D.new()
var _label := Label3D.new()


func _ready() -> void:
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color("8a8f99")
	_part(_cylinder(0.5, 0.18), Vector3(0, 0.09, 0), stone)
	_part(_cylinder(0.3, 0.3), Vector3(0, 0.33, 0), stone)
	var pillar := BoxMesh.new()
	pillar.size = Vector3(0.22, 0.8, 0.22)
	_part(pillar, Vector3(0, 0.88, 0), stone)
	var crystal := SphereMesh.new()
	crystal.radius = 0.16
	crystal.height = 0.32
	_crystal_material.emission_enabled = true
	_part(crystal, Vector3(0, 1.5, 0), _crystal_material)
	_light.position = Vector3(0, 1.5, 0)
	_light.omni_range = 4.0
	add_child(_light)
	_label.text = display_name
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.font_size = 40
	_label.outline_size = 12
	_label.pixel_size = 0.006
	_label.position = Vector3(0, 2.0, 0)
	add_child(_label)
	set_active(active)


## Mensaje al activarlo: el de la hoja PuntosGuardado o, si está vacío, el de la temática.
func activation_message() -> String:
	return message if message != "" else String(THEMES[theme].message)


func set_active(value: bool) -> void:
	active = value
	var glow: Color = THEMES[theme].glow
	_crystal_material.albedo_color = glow if value else Color("4b5060")
	_crystal_material.emission = glow
	_crystal_material.emission_energy_multiplier = 2.0 if value else 0.0
	_light.visible = value
	_light.light_color = glow


func _cylinder(radius: float, height: float) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	return mesh


func _part(mesh: Mesh, pos: Vector3, material: Material) -> void:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = pos
	node.material_override = material
	add_child(node)
