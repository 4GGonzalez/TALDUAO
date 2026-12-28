# CLAUDE: controla el interior de la cabaña.
# - Va en un Area3D que cubre el interior.
# - Al entrar el jugador (grupo "jugador"): el nodo "Techo"
#   (agrupado en Blender) se transparenta y se enciende la luz.
# - Al salir: todo vuelve a la normalidad.
# - "transparency" requiere renderizador Forward+.
# - La puerta usa la animacion "Abrir_puerta" del .glb.
extends Area3D

@export var techo: Node3D
@export var luz: OmniLight3D

func _ready():
    luz.light_energy = 0.0
    body_entered.connect(func(b): _cambiar(b, 0.85, 1.5))
    body_exited.connect(func(b): _cambiar(b, 0.0, 0.0))

func _cambiar(b: Node3D, transp: float, energia: float):
    if not b.is_in_group("jugador"):
        return
    var t := create_tween().set_parallel()
    for m in techo.find_children("*", "MeshInstance3D", true, false):
        t.tween_property(m, "transparency", transp, 0.4)
    t.tween_property(luz, "light_energy", energia, 0.4)