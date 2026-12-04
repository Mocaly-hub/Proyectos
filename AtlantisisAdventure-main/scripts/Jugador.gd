extends CharacterBody2D

signal golpe_de_espada(eje: Vector2, alcance: float, ancho: float, daño: int, impulso: float)
signal pulso_liberado(radio: float, daño: int, impulso: float)
signal esquiva_iniciada(desde: Vector2)

enum Estado { LIBRE, CAMBIANDO_ESPADA, ATAQUE, ESQUIVA, HERIDO, DERROTADO, PULSO, GUARDIA }

const Efecto := preload("res://scripts/EfectoCombate.gd")
const EJES := {
	"abajo": Vector2.DOWN, "arriba": Vector2.UP,
	"izquierda": Vector2.LEFT, "derecha": Vector2.RIGHT,
}
const VELOCIDAD := 150.0
const VELOCIDAD_CARRERA := 230.0
const VELOCIDAD_GUARDIA := 55.0
const ACELERACION := 1900.0
const FRENADO := 2400.0
const MASCARA_ESCENARIO := 1
const DURACION_ESQUIVA := 0.24
const PROTECCION_ESQUIVA := 0.14
const RECARGA_ESQUIVA := 0.50
const TIEMPO_BUFFER := 0.32
const TIEMPO_BUFFER_ESQUIVA := 0.22
const RADIO_PULSO := 76.0
const VENTANA_REPLICA := 1.10
const GIRO_PULSO := ["abajo", "izquierda", "arriba", "derecha"]
const REPLICA := {
	"duracion": 0.27, "contacto": 0.075, "alcance": 82.0, "ancho": 27.0,
	"daño": 23, "impulso": 96.0, "avance": 330.0,
}

# Cada tajo tiene preparación, contacto, recuperación y su propio desplazamiento.
const TAJOS := [
	{"duracion": 0.22, "contacto": 0.060, "alcance": 40.0, "ancho": 22.0, "daño": 10, "impulso": 42.0, "avance": 172.0},
	{"duracion": 0.25, "contacto": 0.075, "alcance": 43.0, "ancho": 25.0, "daño": 11, "impulso": 54.0, "avance": 196.0},
	{"duracion": 0.35, "contacto": 0.115, "alcance": 49.0, "ancho": 31.0, "daño": 17, "impulso": 112.0, "avance": 230.0},
]

const CONTRAATAQUE := {
	"duracion": 0.245, "contacto": 0.065, "alcance": 48.0, "ancho": 24.0,
	"daño": 14, "impulso": 78.0, "avance": 265.0,
}
const RESPUESTA_GUARDIA := {
	"duracion": 0.25, "contacto": 0.060, "alcance": 50.0, "ancho": 26.0,
	"daño": 16, "impulso": 80.0, "avance": 205.0,
}

@export var fuerza_retroceso := 150.0
@export var duracion_retroceso := 0.16

var estado := Estado.LIBRE
var tiempo_estado := 0.0
var tiempo_retroceso := 0.0
var velocidad_retroceso := Vector2.ZERO
var invulnerabilidad := 0.0
var vida_maxima := 100.0
var vida_actual := 100.0
var destello_daño: Tween
var zoom_normal := 1.0
var zoom_escalera := 0.7
var zoom_objetivo := 1.0
var ultima_direccion := "abajo"
var espada_equipada := false
var combo := 0
var golpe_emitido := false
var tajo_actual: Dictionary = {}
var buffer_ataque := 0.0
var buffer_esquiva := 0.0
var recarga := 0.0
var eje_esquiva := Vector2.ZERO
var proxima_estela := 0.0
var pausa_impacto := 0.0
var impulso_camara := Vector2.ZERO
var energia := 0
var buffer_pulso := 0.0
var ventana_replica := 0.0
var objetivo_replica := Vector2.ZERO
var origen_esquiva := Vector2.ZERO
var esquiva_premiada := false
var tajo_cargado := false
var eje_tajo := Vector2.DOWN
var inicio_giro := 0
var eje_mirada := Vector2.DOWN
var respuesta_de_guardia := false
var corriendo := false

# El mapa consulta estos estados al abrir sus diálogos.
var atacando: bool:
	get:
		return estado in [Estado.ATAQUE, Estado.PULSO]
var animando_espada: bool:
	get:
		return estado == Estado.CAMBIANDO_ESPADA

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var color_normal: Color = sprite.self_modulate
@onready var origen_sprite: Vector2 = sprite.position
@onready var camara: Camera2D = $Camera2D
@onready var pantalla_muerte: Control = get_node_or_null("../UI/Interfaz/PantallaMuerte")
@onready var barra_vida: Range = get_node_or_null("../UI/Interfaz/BarraVida")
@onready var texto_vida: Label = get_node_or_null("../UI/Interfaz/BarraVida/TextoVida")


func _ready() -> void:
	sprite.animation_finished.connect(_al_terminar_animacion)
	if barra_vida:
		barra_vida.max_value = vida_maxima
	_actualizar_vida()
	_instalar_barra.call_deferred()


func _instalar_barra() -> void:
	var interfaz := get_node_or_null("../UI/Interfaz")
	if not interfaz or interfaz.has_node("IndicadorCombate"):
		return
	var barra := Control.new()
	barra.name = "IndicadorCombate"
	barra.visible = false
	barra.process_mode = Node.PROCESS_MODE_ALWAYS
	barra.mouse_filter = Control.MOUSE_FILTER_IGNORE
	barra.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	barra.set_script(preload("res://scripts/IndicadorCombate.gd"))
	interfaz.add_child(barra)
	barra.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	barra.offset_left = -111.0
	barra.offset_right = 111.0
	barra.offset_top = -68.0
	barra.offset_bottom = -5.0


func _physics_process(delta: float) -> void:
	invulnerabilidad = maxf(0.0, invulnerabilidad - delta)
	recarga = maxf(0.0, recarga - delta)
	buffer_ataque = maxf(0.0, buffer_ataque - delta)
	buffer_esquiva = maxf(0.0, buffer_esquiva - delta)
	buffer_pulso = maxf(0.0, buffer_pulso - delta)
	ventana_replica = maxf(0.0, ventana_replica - delta)
	var direccion := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")

	if Input.is_action_just_pressed("pulso") and espada_equipada and energia == 100 and estado != Estado.PULSO:
		buffer_pulso = TIEMPO_BUFFER
	if Input.is_action_just_pressed("atacar") and (espada_equipada or estado == Estado.CAMBIANDO_ESPADA):
		buffer_ataque = TIEMPO_BUFFER
	if Input.is_action_just_pressed("esquivar") and recarga <= TIEMPO_BUFFER_ESQUIVA:
		buffer_esquiva = TIEMPO_BUFFER_ESQUIVA

	camara.offset = camara.offset.lerp(impulso_camara, 1.0 - exp(-40.0 * delta))
	impulso_camara = impulso_camara.move_toward(Vector2.ZERO, 31.0 * delta)
	if pausa_impacto > 0.0:
		pausa_impacto = maxf(0.0, pausa_impacto - delta)
		return

	tiempo_estado += delta
	match estado:
		Estado.LIBRE:
			_mover(direccion, delta)
		Estado.CAMBIANDO_ESPADA:
			velocity = velocity.move_toward(Vector2.ZERO, FRENADO * delta)
		Estado.ATAQUE:
			_procesar_ataque(direccion)
		Estado.ESQUIVA:
			_procesar_esquiva(direccion)
		Estado.GUARDIA:
			_procesar_guardia(direccion, delta)
		Estado.PULSO:
			_procesar_pulso(direccion)
		Estado.HERIDO:
			tiempo_retroceso = maxf(0.0, duracion_retroceso - tiempo_estado)
			velocity = velocidad_retroceso * (tiempo_retroceso / duracion_retroceso)
			if tiempo_retroceso <= 0.0:
				_cambiar_estado(Estado.LIBRE)
		Estado.DERROTADO:
			return

	move_and_slide()
	if estado == Estado.ATAQUE and not golpe_emitido and tiempo_estado >= float(tajo_actual.contacto):
		_impactar()

	z_index = 2 if obtener_datos_suelo(Vector2.ZERO) == "stair" else 1
	var zoom_actual := lerpf(camara.zoom.x, zoom_objetivo, 1.0 - exp(-3.0 * delta))
	camara.zoom = Vector2.ONE * zoom_actual


func _mover(direccion: Vector2, delta: float) -> void:
	if direccion.length_squared() > 0.04:
		eje_mirada = direccion.normalized()
		ultima_direccion = _lado(direccion)
	if buffer_esquiva > 0.0 and recarga <= 0.0:
		_esquivar(direccion)
	elif buffer_pulso > 0.0:
		_iniciar_pulso()
	elif Input.is_action_just_pressed("espada"):
		_cambiar_espada()
	elif espada_equipada and buffer_ataque > 0.0:
		_iniciar_tajo(1, direccion)
	elif espada_equipada and Input.is_action_pressed("proteger"):
		_iniciar_guardia(direccion, delta)
	else:
		var aceleracion := FRENADO if direccion == Vector2.ZERO else ACELERACION
		corriendo = Input.is_action_pressed("correr") and direccion.length_squared() > 0.04
		var rapidez := VELOCIDAD_CARRERA if corriendo else VELOCIDAD
		velocity = velocity.move_toward(direccion * rapidez, aceleracion * delta)
		actualizar_animacion_y_direccion(velocity / VELOCIDAD)


func actualizar_animacion_y_direccion(direccion: Vector2) -> void:
	var caminando := direccion.length_squared() > 0.025
	var prefijo := "c_espada_" if espada_equipada else "caminar_"
	if caminando and corriendo:
		prefijo = "correr_armado_" if espada_equipada else "correr_"
	elif not caminando:
		prefijo = "e_quieto_" if espada_equipada else "quieto_"
	var animacion := StringName(prefijo + _lado_con_espejo())
	# Conserva el paso de la animación al girar para mantener el ritmo de pisadas.
	var anterior := String(sprite.animation)
	if caminando and sprite.animation != animacion and (anterior.begins_with("caminar_") or anterior.begins_with("c_espada_") or anterior.begins_with("correr_")):
		var fase := (float(sprite.frame) + sprite.frame_progress) / sprite.sprite_frames.get_frame_count(sprite.animation)
		sprite.play(animacion)
		var fotograma := fase * sprite.sprite_frames.get_frame_count(animacion)
		sprite.set_frame_and_progress(floori(fotograma), fposmod(fotograma, 1.0))
	var ritmo := lerpf(0.68, 1.0, clampf(direccion.length(), 0.0, 1.0)) if caminando else 1.0
	sprite.play(animacion, ritmo)
	var fase_paso := (sprite.frame + sprite.frame_progress) / sprite.sprite_frames.get_frame_count(animacion)
	var salto := absf(sin(fase_paso * TAU)) if corriendo and caminando else 0.0
	sprite.position = origen_sprite + Vector2(0, -roundf(salto * 2.5))
	sprite.scale = Vector2(1.0 + salto * 0.025, 1.0 - salto * 0.035)
	sprite.skew = EJES[ultima_direccion].x * 0.075 if corriendo else 0.0


func _lado(direccion: Vector2) -> String:
	if absf(absf(direccion.x) - absf(direccion.y)) < 0.05 and direccion.dot(EJES[ultima_direccion]) > 0.0:
		return ultima_direccion
	if absf(direccion.x) > absf(direccion.y):
		return "derecha" if direccion.x > 0 else "izquierda"
	return "arriba" if direccion.y < 0 else "abajo"


func _lado_con_espejo() -> String:
	sprite.flip_h = ultima_direccion == "izquierda"
	return "derecha" if sprite.flip_h else ultima_direccion


func _cambiar_estado(nuevo: Estado) -> void:
	if estado == Estado.PULSO and not golpe_emitido:
		$SonidoPulso.stop()
	estado = nuevo
	corriendo = false
	tiempo_estado = 0.0
	sprite.position = origen_sprite
	sprite.rotation = 0.0
	sprite.skew = 0.0
	sprite.scale = Vector2.ONE
	if nuevo != Estado.ATAQUE:
		combo = 0
		tajo_actual = {}


func _cambiar_espada() -> void:
	_cambiar_estado(Estado.CAMBIANDO_ESPADA)
	var nombre := StringName("s_espada_" + _lado_con_espejo())
	if espada_equipada:
		sprite.play(nombre, -1.6, true)
	else:
		sprite.play(nombre, 1.75)


func _al_terminar_animacion() -> void:
	if estado == Estado.CAMBIANDO_ESPADA:
		espada_equipada = not espada_equipada
		_cambiar_estado(Estado.LIBRE)


func _iniciar_tajo(numero: int, direccion: Vector2, desde_esquiva := false) -> void:
	_cambiar_estado(Estado.ATAQUE)
	combo = numero
	var replica := ventana_replica > 0.0 and numero == 1
	tajo_actual = CONTRAATAQUE if desde_esquiva else TAJOS[combo - 1]
	if replica:
		tajo_actual = RESPUESTA_GUARDIA if respuesta_de_guardia else REPLICA
		ventana_replica = 0.0
		direccion = global_position.direction_to(objetivo_replica)
	golpe_emitido = false
	tajo_cargado = false
	buffer_ataque = 0.0
	eje_tajo = direccion.normalized() if direccion.length_squared() > 0.04 else eje_mirada
	eje_mirada = eje_tajo
	if direccion.length_squared() > 0.04:
		ultima_direccion = _lado(direccion)
	var prefijo := "contraataque" if desde_esquiva or replica else "combo_%d" % combo
	sprite.play("%s_%s" % [prefijo, _lado_con_espejo()])
	sprite.pause()
	sprite.set_frame_and_progress(0, 0.0)
	# El nuevo tajo conserva un poco de avance desde el primer cuadro.
	velocity = eje_tajo * float(tajo_actual.avance) * 0.43


func _procesar_ataque(direccion: Vector2) -> void:
	var contacto: float = tajo_actual.contacto
	var resto: float = tajo_actual.duracion - tiempo_estado
	if golpe_emitido and tiempo_estado >= contacto + 0.025 and buffer_esquiva > 0.0 and recarga <= 0.0:
		_esquivar(direccion)
		return
	if golpe_emitido and buffer_pulso > 0.0:
		_iniciar_pulso()
		return
	if golpe_emitido and tiempo_estado >= contacto + 0.07 and Input.is_action_pressed("proteger") and buffer_ataque <= 0.0:
		_cambiar_estado(Estado.GUARDIA)
		_pose_guardia()
		return
	if golpe_emitido and resto <= 0.080 and combo < TAJOS.size() and buffer_ataque > 0.0:
		_iniciar_tajo(combo + 1, direccion)
		return
	if resto <= 0.0:
		_cambiar_estado(Estado.LIBRE)
		velocity = direccion * VELOCIDAD * 0.92
		actualizar_animacion_y_direccion(velocity / VELOCIDAD)
		return

	var eje := eje_tajo
	if tiempo_estado < contacto:
		velocity = eje * float(tajo_actual.avance) * 0.43
		sprite.frame = 0
	elif tiempo_estado < contacto + 0.064:
		var impulso := 1.0 - (tiempo_estado - contacto) / 0.064
		velocity = eje * float(tajo_actual.avance) * impulso + direccion * 50.0 * (1.0 - impulso)
		sprite.frame = 1
	else:
		velocity = direccion * VELOCIDAD * 0.92
		sprite.frame = 2


func _impactar() -> void:
	golpe_emitido = true
	var tajo := tajo_actual
	var eje := eje_tajo
	$SonidoEspada.pitch_scale = [1.12, 1.01, 0.82][combo - 1]
	$SonidoEspada.play()
	var arco := _crear_efecto(Efecto.Tipo.TAJO, global_position - Vector2(0, 13), eje)
	arco.paso = 3 if tajo in [CONTRAATAQUE, REPLICA, RESPUESTA_GUARDIA] else combo - 1
	arco.alcance = tajo.alcance
	arco.duracion = 0.19 if combo < 3 else 0.26
	if tajo == REPLICA:
		var filo := _crear_efecto(Efecto.Tipo.REPLICA, arco.global_position, eje)
		filo.alcance = tajo.alcance
		filo.duracion = 0.19
	golpe_de_espada.emit(eje, tajo.alcance, tajo.ancho, tajo.daño, tajo.impulso)

	for angulo in [0.0, -0.43, 0.43]:
		var rayo := eje.rotated(angulo)
		var choque := choque_escenario(global_position + rayo * float(tajo.alcance))
		if choque.is_empty():
			continue
		var metal: bool = choque.collider.is_in_group("metal")
		var tipo := Efecto.Tipo.METAL if metal else Efecto.Tipo.POLVO
		_crear_efecto(tipo, choque.position - Vector2(0, 13), choque.normal)
		if metal:
			pausa_impacto = maxf(pausa_impacto, 0.03)
			impulso_camara = eje * 2.0
			$SonidoMetal.play()
			if choque.collider.has_method("rebotar"):
				choque.collider.rebotar()
		break


func confirmar_impacto(punto: Vector2, eje: Vector2) -> void:
	if estado == Estado.ATAQUE and not tajo_cargado:
		tajo_cargado = true
		var ganancia: int = 22 if tajo_actual == REPLICA else [14, 18, 26][combo - 1]
		energia = mini(100, energia + ganancia)
	if estado != Estado.PULSO:
		var fuerte := combo == 3 or tajo_actual == REPLICA
		pausa_impacto = 0.045 if fuerte else 0.019
		impulso_camara = eje * (4.0 if fuerte else 2.0)
	_crear_efecto(Efecto.Tipo.IMPACTO, punto - Vector2(0, 17), eje)


func choque_escenario(destino: Vector2) -> Dictionary:
	var consulta := PhysicsRayQueryParameters2D.create(global_position, destino, MASCARA_ESCENARIO, [get_rid()])
	return get_world_2d().direct_space_state.intersect_ray(consulta)


func _esquivar(direccion: Vector2) -> void:
	_cambiar_estado(Estado.ESQUIVA)
	recarga = RECARGA_ESQUIVA
	buffer_esquiva = 0.0
	buffer_ataque = 0.0
	origen_esquiva = global_position
	esquiva_premiada = false
	eje_esquiva = direccion.normalized() if direccion.length_squared() > 0.04 else eje_mirada
	eje_mirada = eje_esquiva
	ultima_direccion = _lado(eje_esquiva)
	proxima_estela = 0.0
	sprite.play("esquiva_" + _lado_con_espejo())
	sprite.pause()
	sprite.set_frame_and_progress(0, 0.0)
	velocity = eje_esquiva * 360.0
	_crear_efecto(Efecto.Tipo.POLVO, global_position, -eje_esquiva)
	esquiva_iniciada.emit(origen_esquiva)


func _procesar_esquiva(direccion: Vector2) -> void:
	if tiempo_estado >= PROTECCION_ESQUIVA and buffer_pulso > 0.0:
		_iniciar_pulso()
		return
	if tiempo_estado >= PROTECCION_ESQUIVA and espada_equipada and buffer_ataque > 0.0:
		_iniciar_tajo(1, direccion, true)
		return
	var fase := clampf(tiempo_estado / DURACION_ESQUIVA, 0.0, 1.0)
	if fase >= 1.0:
		_cambiar_estado(Estado.LIBRE)
		velocity = direccion * VELOCIDAD * 0.75
		actualizar_animacion_y_direccion(velocity / VELOCIDAD)
		return

	velocity = eje_esquiva * lerpf(360.0, 85.0, fase)
	sprite.frame = mini(int(fase * 4.0), 3)
	var inclinacion := sin(fase * PI)
	sprite.position = origen_sprite + Vector2(eje_esquiva.x * 4.0, 9.0) * inclinacion
	sprite.rotation = eje_esquiva.x * 0.28 * inclinacion
	sprite.scale = Vector2(1.0 + 0.06 * inclinacion, 1.0 - 0.25 * inclinacion)
	if tiempo_estado >= proxima_estela and fase < 0.82 and get_real_velocity().length_squared() > 2500.0:
		proxima_estela = tiempo_estado + 0.047
		var estela := _crear_efecto(Efecto.Tipo.ESTELA, sprite.global_position, eje_esquiva)
		estela.textura = sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)
		estela.pose = sprite.global_transform
		estela.pose.origin = Vector2.ZERO
		estela.invertido = sprite.flip_h
		estela.duracion = 0.15


func en_esquiva_protegida() -> bool:
	return estado == Estado.ESQUIVA and tiempo_estado < PROTECCION_ESQUIVA


func marcar_esquiva_perfecta(origen_garra: Vector2) -> void:
	if esquiva_premiada or not en_esquiva_protegida():
		return
	esquiva_premiada = true
	respuesta_de_guardia = false
	objetivo_replica = origen_garra
	ventana_replica = VENTANA_REPLICA
	energia = mini(100, energia + 38)
	var anillo := _crear_efecto(Efecto.Tipo.PERFECTA, global_position - Vector2(0, 15), eje_esquiva)
	anillo.duracion = 0.33
	$SonidoPerfecta.play()


func _iniciar_guardia(direccion: Vector2, delta: float) -> void:
	_cambiar_estado(Estado.GUARDIA)
	_procesar_guardia(direccion, delta)


func _procesar_guardia(direccion: Vector2, delta: float) -> void:
	if buffer_esquiva > 0.0 and recarga <= 0.0:
		_esquivar(direccion)
	elif buffer_pulso > 0.0:
		_iniciar_pulso()
	elif buffer_ataque > 0.0 and ventana_replica > 0.0:
		_iniciar_tajo(1, direccion)
	elif Input.is_action_just_pressed("espada"):
		_cambiar_espada()
	elif not Input.is_action_pressed("proteger"):
		_cambiar_estado(Estado.LIBRE)
		_mover(direccion, delta)
	else:
		velocity = velocity.move_toward(direccion * VELOCIDAD_GUARDIA, FRENADO * delta)
		if direccion.length_squared() > 0.04 and ventana_replica <= 0.0:
			eje_mirada = direccion.normalized()
			ultima_direccion = _lado(eje_mirada)
		_pose_guardia()


func _pose_guardia() -> void:
	sprite.play("guardia_" + _lado_con_espejo())
	sprite.scale = Vector2(1.035, 0.95)
	sprite.position = origen_sprite + Vector2(0, 1)


func _bloquear(origen: Vector2) -> void:
	eje_mirada = global_position.direction_to(origen)
	ultima_direccion = _lado(eje_mirada)
	objetivo_replica = origen
	respuesta_de_guardia = true
	ventana_replica = VENTANA_REPLICA
	_pose_guardia()
	var contacto := global_position + eje_mirada * 11.0 - Vector2(0, 16)
	_crear_efecto(Efecto.Tipo.METAL, contacto, eje_mirada)
	$SonidoMetal.play()


func _iniciar_pulso() -> void:
	_cambiar_estado(Estado.PULSO)
	buffer_pulso = 0.0
	buffer_ataque = 0.0
	golpe_emitido = false
	inicio_giro = GIRO_PULSO.find(ultima_direccion)
	velocity *= 0.22
	sprite.play("combo_3_" + _lado_con_espejo())
	sprite.pause()
	sprite.frame = 0
	$SonidoPulso.play()


func _procesar_pulso(direccion: Vector2) -> void:
	if tiempo_estado < 0.10:
		velocity = Vector2.ZERO
		sprite.scale = Vector2(1.05, 0.94)
		return
	if not golpe_emitido:
		golpe_emitido = true
		energia = 0
		pulso_liberado.emit(RADIO_PULSO, 24, 175.0)
		var onda := _crear_efecto(Efecto.Tipo.PULSO, global_position, Vector2.RIGHT)
		onda.alcance = RADIO_PULSO
		onda.duracion = 0.31
		impulso_camara = Vector2(0, -4)
	sprite.scale = Vector2.ONE
	var cuarto := clampi(int((tiempo_estado - 0.10) / 0.042), 0, 4)
	var lado: String = GIRO_PULSO[(inicio_giro + cuarto) % 4]
	sprite.flip_h = lado == "izquierda"
	sprite.animation = "combo_3_" + ("derecha" if sprite.flip_h else lado)
	sprite.frame = 1 if cuarto < 4 else 2
	velocity = direccion * VELOCIDAD * 0.64
	if tiempo_estado >= 0.18 and buffer_esquiva > 0.0 and recarga <= 0.0:
		_esquivar(direccion)
	elif tiempo_estado >= 0.32:
		_cambiar_estado(Estado.LIBRE)
		actualizar_animacion_y_direccion(direccion)


func _crear_efecto(tipo: Efecto.Tipo, punto: Vector2, eje: Vector2) -> Efecto:
	var efecto := Efecto.new()
	efecto.tipo = tipo
	efecto.eje = eje
	efecto.z_index = 0 if tipo == Efecto.Tipo.ESTELA else 4
	get_parent().add_child(efecto)
	efecto.global_position = punto
	return efecto


func recibir_daño(cantidad: float, origen: Vector2 = Vector2.INF) -> void:
	if cantidad > 0.0:
		if invulnerabilidad > 0.0 or vida_actual <= 0.0 or en_esquiva_protegida():
			return
		if estado == Estado.GUARDIA and origen.is_finite():
			_bloquear(origen)
			return
		_cambiar_estado(Estado.HERIDO)
		invulnerabilidad = 0.36
		buffer_ataque = 0.0
		buffer_esquiva = 0.0
		buffer_pulso = 0.0
		ventana_replica = 0.0
		tiempo_retroceso = duracion_retroceso
		velocidad_retroceso = Vector2.ZERO
		if origen.is_finite():
			var empuje := origen.direction_to(global_position)
			if empuje == Vector2.ZERO:
				empuje = -EJES[ultima_direccion]
			velocidad_retroceso = empuje * fuerza_retroceso
			_crear_efecto(Efecto.Tipo.IMPACTO, global_position - Vector2(0, 16), empuje)
		actualizar_animacion_y_direccion(Vector2.ZERO)
		$SonidoGolpe.play()
		if destello_daño and destello_daño.is_valid():
			destello_daño.kill()
		sprite.self_modulate = Color(1.0, 0.42, 0.40, color_normal.a)
		destello_daño = create_tween()
		destello_daño.tween_property(sprite, "self_modulate", color_normal, 0.20)

	vida_actual = clampf(vida_actual - cantidad, 0.0, vida_maxima)
	_actualizar_vida()
	if vida_actual <= 0.0:
		_cambiar_estado(Estado.DERROTADO)
		if pantalla_muerte:
			pantalla_muerte.show()
			get_tree().paused = true


func _actualizar_vida() -> void:
	if barra_vida:
		barra_vida.value = vida_actual
	if texto_vida:
		texto_vida.text = "%d / %d" % [vida_actual, vida_maxima]


func detener_para_dialogo() -> void:
	pausa_impacto = 0.0
	buffer_pulso = 0.0
	ventana_replica = 0.0
	buffer_esquiva = 0.0
	buffer_ataque = 0.0
	velocity = Vector2.ZERO
	if estado != Estado.DERROTADO:
		_cambiar_estado(Estado.LIBRE)
		actualizar_animacion_y_direccion(Vector2.ZERO)
	set_physics_process(false)


func obtener_datos_suelo(offset_anticipacion: Vector2) -> String:
	var tilemap: TileMapLayer = get_node_or_null("../TileMapLayers/Escalera + sombra")
	if not tilemap:
		return ""
	var posicion_revision := global_position + Vector2(0, 10) + offset_anticipacion
	var celda := tilemap.local_to_map(tilemap.to_local(posicion_revision))
	var datos_celda := tilemap.get_cell_tile_data(celda)
	return datos_celda.get_custom_data("stair") if datos_celda else ""
