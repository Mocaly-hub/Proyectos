extends Area2D

@onready var icono_pregunta = $Signo
@onready var icono_f = $Tecla
@onready var npc = $NPC

var jugador_cerca = false
var dialogo_zorro = false

func _ready():
	icono_pregunta.visible = true
	icono_f.visible = false

	npc.play("default")
	icono_pregunta.play()
	icono_f.play()


func _process(_delta):
	if dialogo_zorro and not Global.hay_dialogo_activo():
		dialogo_zorro = false
		npc.play("default")


func _on_body_entered(body):
	if body.name == "Jugador":
		jugador_cerca = true
		icono_pregunta.visible = false
		icono_f.visible = true


func _on_body_exited(body):
	if body.name == "Jugador":
		jugador_cerca = false
		icono_pregunta.visible = true
		icono_f.visible = false


func _unhandled_input(event):
	if jugador_cerca and not Global.hay_dialogo_activo() and event.is_action_pressed("interactuar"):
		dialogo_zorro = true
		npc.play("hablando")
		Global.mostrar_dialogo("inicio_zorro")
		get_viewport().set_input_as_handled()
