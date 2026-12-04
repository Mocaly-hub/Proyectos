extends AudioStreamPlayer2D

const PISADAS := [
	preload("res://Assets/Sonidos/Combate/paso_L.ogg"),
	preload("res://Assets/Sonidos/Combate/paso_R.ogg")
]
var pie := 0
var ultimo_paso := -1.0
@onready var cuerpo: CharacterBody2D = get_parent()
@onready var sprite: AnimatedSprite2D = cuerpo.get_node("AnimatedSprite2D")

func _ready() -> void:
	sprite.frame_changed.connect(_apoyar_pie)

func _apoyar_pie() -> void:
	var animacion := String(sprite.animation)
	var carrera := animacion.begins_with("correr_")
	if not (carrera or animacion.begins_with("caminar_") or animacion.begins_with("c_espada_")):
		return
	var segundo_apoyo := 3 if carrera else 2
	if (sprite.frame != 0 and sprite.frame != segundo_apoyo) or cuerpo.get_real_velocity().length() < 2.0:
		return
	if cuerpo.get("tiempo_retroceso") and cuerpo.tiempo_retroceso > 0.0:
		return
	# Girar no debe añadir una pisada inmediata al reiniciar la animación.
	var ahora := Time.get_ticks_msec() / 1000.0
	if ahora - ultimo_paso < 0.16:
		return
	ultimo_paso = ahora
	stream = PISADAS[pie]
	pie = 1 - pie
	pitch_scale = randf_range(0.97, 1.03)
	play()
