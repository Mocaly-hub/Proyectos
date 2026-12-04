
extends CharacterBody2D

@export var velocidad = 25.0
@export var distancia_maxima = 100.0

var direccion = Vector2.ZERO
var tiempo = 0.0
var caminando = false
var posicion_inicial = Vector2.ZERO

func _ready():
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	posicion_inicial = global_position
	cambiar_estado()

func _physics_process(delta):
	tiempo -= delta

	if tiempo <= 0:
		cambiar_estado()

	if caminando:
		velocity = direccion * velocidad
	else:
		velocity = Vector2.ZERO

	if global_position.distance_to(posicion_inicial) > distancia_maxima:
		direccion = global_position.direction_to(posicion_inicial)
		tiempo = 1.0
		caminando = true
		actualizar_animacion()

	move_and_slide()

	if caminando and get_slide_collision_count() > 0:
		cambiar_estado()

func cambiar_estado():
	tiempo = randf_range(1.0, 3.0)
	caminando = randf() > 0.35

	if not caminando:
		velocity = Vector2.ZERO
		$AnimatedSprite2D.stop()
		return

	var direcciones = [
		Vector2.UP,
		Vector2.DOWN,
		Vector2.LEFT,
		Vector2.RIGHT
	]

	direccion = direcciones.pick_random()
	actualizar_animacion()

func actualizar_animacion():
	if abs(direccion.x) > abs(direccion.y):
		if direccion.x > 0:
			$AnimatedSprite2D.play("caminar_derecha")
		else:
			$AnimatedSprite2D.play("camina_izquierda")
	else:
		if direccion.y > 0:
			$AnimatedSprite2D.play("caminar_abajo")
		else:
			$AnimatedSprite2D.play("caminar_arriba")
