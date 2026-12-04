extends CharacterBody2D

# Se asigna desde el Inspector, una vez colocado el Zombie en el nivel.
@export var jugador: CharacterBody2D
@export var velocidad := 45.0
@export var distancia_deteccion := 96.0
@export var distancia_abandono := 160.0
@export var alcance_garra := 23.0
@export var vida_maxima := 30
@export var daño_garra := 10

const EJES := {
	"arriba": Vector2.UP,
	"abajo": Vector2.DOWN,
	"izquierda": Vector2.LEFT,
	"derecha": Vector2.RIGHT
}

enum Estado { LIBRE, ATACANDO, HERIDO, MUERTO }

const AVISO_BLANCO := 0.40
const TOLERANCIA_ANTICIPACION := 0.07

var estado := Estado.LIBRE
var direccion := "abajo"
var vida: int
var espera_ataque := 0.0
var persiguiendo := false
var tiempo_gruñido := 0.0
var retroceso := Vector2.ZERO
var destello: Tween
var eje_garra := Vector2.DOWN
var barrido := false
var siguiente_barrido := false
var reloj_garra := 0.0
var garra_resuelta := false
var garra_eludida := false
var radio_garra := 0.0
var semiangulo := 0.0
var anticipacion := 0.0

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var destello_visible: Node2D = $AvisoBlanco
var barra := ProgressBar.new()


func _ready() -> void:
	vida = vida_maxima

	# Barra sobre la cabeza. Aparece al recibir el primer golpe.
	add_child(barra)
	barra.show_percentage = false
	barra.mouse_filter = Control.MOUSE_FILTER_IGNORE
	barra.max_value = vida_maxima
	barra.value = vida

	var fondo := StyleBoxFlat.new()
	fondo.bg_color = Color("#392e36")
	barra.add_theme_stylebox_override("background", fondo)

	var relleno := StyleBoxFlat.new()
	relleno.bg_color = Color("#ef806c")
	barra.add_theme_stylebox_override("fill", relleno)

	barra.size = Vector2(22, 3)
	barra.position = Vector2(-11, -54)
	barra.hide()

	sprite.animation_finished.connect(_al_terminar_animacion)
	sprite.play("quieto_abajo")

	if jugador:
		jugador.connect("golpe_de_espada", _al_recibir_espadazo)
		jugador.connect("pulso_liberado", _al_recibir_pulso)
		jugador.connect("esquiva_iniciada", _al_iniciar_esquiva)
	else:
		push_warning("Asigna el nodo Jugador en el Inspector de la instancia de Zombie.")


func _physics_process(delta: float) -> void:
	if Global.hay_dialogo_activo() or not is_instance_valid(jugador) or estado == Estado.MUERTO:
		return
	if estado == Estado.HERIDO:
		velocity = retroceso
		move_and_slide()
		retroceso = retroceso.move_toward(Vector2.ZERO, 640.0 * delta)
		return
	if estado == Estado.ATACANDO:
		_procesar_garra(delta)
		return

	espera_ataque = maxf(0.0, espera_ataque - delta)
	var distancia := global_position.distance_to(jugador.global_position)

	var perseguia := persiguiendo
	var limite := maxf(distancia_abandono, distancia_deteccion) if persiguiendo else distancia_deteccion
	persiguiendo = distancia <= limite
	if not persiguiendo:
		velocity = Vector2.ZERO
		sprite.play("quieto_" + direccion)
		return

	tiempo_gruñido -= delta
	if not perseguia or tiempo_gruñido <= 0.0:
		$SonidoGrunido.pitch_scale = randf_range(0.92, 1.06)
		$SonidoGrunido.play()
		tiempo_gruñido = $SonidoGrunido.stream.get_length() + randf_range(1.5, 2.5)

	var hacia_jugador := global_position.direction_to(jugador.global_position)
	direccion = _direccion_de(hacia_jugador)

	# Cede espacio entre ataques si el héroe sigue avanzando a quemarropa.
	if distancia < alcance_garra - 1.5 and espera_ataque > 0.0:
		velocity = -hacia_jugador * velocidad * 0.74
		move_and_slide()
		sprite.play("caminar_" + _direccion_de(velocity), 0.78)
	elif distancia > alcance_garra:
		velocity = hacia_jugador * velocidad
		move_and_slide()
		sprite.play("caminar_" + direccion)
	elif espera_ataque <= 0.0:
		velocity = Vector2.ZERO
		estado = Estado.ATACANDO
		eje_garra = hacia_jugador if hacia_jugador != Vector2.ZERO else EJES[direccion]
		barrido = siguiente_barrido
		siguiente_barrido = not barrido
		reloj_garra = 0.0
		garra_resuelta = false
		garra_eludida = false
		radio_garra = alcance_garra + (15.0 if barrido else 4.0)
		semiangulo = deg_to_rad(80.0 if barrido else 42.0)
		anticipacion = 0.76 if barrido else 0.56
		_avisar_ataque()
		$SonidoAtaque.play()
		sprite.play("atacar_" + direccion)
		sprite.pause()
		sprite.frame = 0
		queue_redraw()
	else:
		velocity = Vector2.ZERO
		sprite.play("quieto_" + direccion)


func _direccion_de(vector: Vector2) -> String:
	if absf(vector.x) > absf(vector.y):
		return "derecha" if vector.x > 0 else "izquierda"
	return "abajo" if vector.y >= 0 else "arriba"


func _procesar_garra(delta: float) -> void:
	reloj_garra += delta
	queue_redraw()
	destello_visible.visible = not garra_eludida and reloj_garra >= anticipacion - AVISO_BLANCO and reloj_garra < anticipacion
	if reloj_garra < anticipacion:
		sprite.frame = 1 if reloj_garra >= anticipacion * 0.45 else 0
		return
	sprite.frame = 2 if reloj_garra < anticipacion + 0.12 else 3
	if not garra_resuelta:
		garra_resuelta = true
		if not garra_eludida:
			if jugador.en_esquiva_protegida() and (_alcanza(jugador.origen_esquiva) or _alcanza(jugador.global_position)):
				jugador.marcar_esquiva_perfecta(global_position)
			elif _alcanza(jugador.global_position):
				jugador.recibir_daño(daño_garra + (5 if barrido else 0), global_position)
	if reloj_garra >= anticipacion + (0.40 if barrido else 0.28):
		_al_terminar_animacion()


func _al_iniciar_esquiva(desde: Vector2) -> void:
	if estado != Estado.ATACANDO or garra_resuelta or garra_eludida:
		return
	if anticipacion - reloj_garra <= AVISO_BLANCO + TOLERANCIA_ANTICIPACION and _alcanza(desde):
		garra_eludida = true
		destello_visible.hide()
		jugador.marcar_esquiva_perfecta(global_position)
		queue_redraw()


func _alcanza(punto: Vector2) -> bool:
	var diferencia := punto - global_position
	if diferencia.length_squared() > radio_garra * radio_garra or absf(eje_garra.angle_to(diferencia)) > semiangulo:
		return false
	var rayo := PhysicsRayQueryParameters2D.create(global_position, punto, jugador.MASCARA_ESCENARIO, [get_rid(), jugador.get_rid()])
	return get_world_2d().direct_space_state.intersect_ray(rayo).is_empty()


func _draw() -> void:
	if estado != Estado.ATACANDO or garra_eludida or reloj_garra > anticipacion + 0.075:
		return
	var progreso := clampf(reloj_garra / anticipacion, 0.0, 1.0)
	var color := Color("#ffa260") if barrido else Color("#ffd886")
	var inicio := eje_garra.angle() - semiangulo
	var fin := eje_garra.angle() + semiangulo
	var zona := PackedVector2Array([Vector2.ZERO])
	for i in 17:
		zona.append(Vector2.from_angle(lerpf(inicio, fin, i / 16.0)) * radio_garra)
	draw_colored_polygon(zona, Color(color, 0.14 + progreso * 0.15))
	draw_line(Vector2.ZERO, zona[1], Color(color, 0.66), 1.0)
	draw_line(Vector2.ZERO, zona[-1], Color(color, 0.66), 1.0)
	draw_arc(Vector2.ZERO, radio_garra, inicio, fin, 17, Color(color, 0.8), 1.0)
	draw_arc(Vector2.ZERO, maxf(1.0, radio_garra * progreso), inicio, fin, 17, color, 2.0)
	if reloj_garra >= anticipacion - AVISO_BLANCO and reloj_garra < anticipacion:
		var punta := (eje_garra * radio_garra).round()
		draw_line(punta - Vector2(4, 0), punta + Vector2(4, 0), Color.WHITE, 2.0)
		draw_line(punta - Vector2(0, 4), punta + Vector2(0, 4), Color.WHITE, 2.0)


func _avisar_ataque() -> void:
	if destello and destello.is_valid():
		destello.kill()
	sprite.self_modulate = Color("#fff2ce")
	destello = create_tween()
	destello.tween_property(sprite, "self_modulate", Color("#ffb19b"), 0.12)
	destello.tween_property(sprite, "self_modulate", Color.WHITE, 0.13)


func _al_recibir_espadazo(eje: Vector2, alcance: float, ancho: float, daño: int, impulso: float) -> void:
	if estado == Estado.MUERTO or Global.hay_dialogo_activo():
		return

	var diferencia := global_position - jugador.global_position
	if diferencia.dot(eje) <= 0.0 or diferencia.length_squared() > alcance * alcance or absf(diferencia.cross(eje)) > ancho:
		return
	_aplicar_impacto(diferencia, daño, impulso)


func _al_recibir_pulso(radio: float, daño: int, impulso: float) -> void:
	if estado == Estado.MUERTO or Global.hay_dialogo_activo():
		return
	var diferencia := global_position - jugador.global_position
	if diferencia.length_squared() <= radio * radio:
		_aplicar_impacto(diferencia, daño, impulso)


func _aplicar_impacto(diferencia: Vector2, daño: int, impulso: float) -> void:
	if not jugador.choque_escenario(global_position).is_empty():
		return
	destello_visible.hide()

	var vida_anterior := vida
	vida = maxi(0, vida - daño)
	retroceso = diferencia.normalized() * impulso
	jugador.confirmar_impacto(global_position, diferencia.normalized())
	if destello and destello.is_valid():
		destello.kill()
	sprite.self_modulate = Color("#fff1c2")
	destello = create_tween()
	destello.tween_property(sprite, "self_modulate", Color.WHITE, 0.12)
	if vida < vida_anterior:
		_mostrar_daño(vida_anterior - vida)
		$SonidoImpacto.play()
	barra.value = vida
	velocity = Vector2.ZERO
	direccion = _direccion_de(-diferencia)
	queue_redraw()

	if vida == 0:
		estado = Estado.MUERTO
		$SonidoAtaque.stop()
		$SonidoGrunido.stop()
		$SonidoPasos.stop()
		$SonidoMuerte.play()
		barra.hide()
		collision_layer = 0
		collision_mask = 0
		sprite.play("muerte_" + direccion)
	else:
		estado = Estado.HERIDO
		$SonidoGrunido.stop()
		$SonidoPasos.stop()
		$SonidoAtaque.stop()
		barra.show()
		sprite.stop()
		sprite.play("herido_" + direccion, 1.35)


func _al_terminar_animacion() -> void:
	if estado == Estado.MUERTO:
		if $SonidoMuerte.playing:
			await $SonidoMuerte.finished
		queue_free()
	elif estado == Estado.ATACANDO or estado == Estado.HERIDO:
		estado = Estado.LIBRE
		espera_ataque = 0.60
		sprite.play("quieto_" + direccion)

func _mostrar_daño(cantidad: int) -> void:
	var numero := Label.new()
	numero.text = str(cantidad)
	numero.mouse_filter = Control.MOUSE_FILTER_IGNORE
	numero.add_theme_font_size_override("font_size", 12)
	numero.add_theme_color_override("font_color", Color("#ffe69c"))
	numero.add_theme_color_override("font_outline_color", Color("#34252c"))
	numero.add_theme_constant_override("outline_size", 3)
	# El número del último impacto termina de subir aunque el Zombie desaparezca.
	get_parent().add_child(numero)
	numero.z_index = 6
	numero.global_position = (barra.global_position + Vector2(
		(barra.size.x - numero.size.x) * 0.5, -numero.size.y - 1.0)).round()
	var vuelo := numero.create_tween().set_parallel(true)
	vuelo.tween_property(numero, "position:y", numero.position.y - 22.0, 0.62)
	vuelo.tween_property(numero, "modulate:a", 0.0, 0.24).set_delay(0.38)
	vuelo.chain().tween_callback(numero.queue_free)
