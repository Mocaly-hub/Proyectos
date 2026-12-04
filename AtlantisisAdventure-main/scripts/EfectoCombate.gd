extends Node2D

enum Tipo { TAJO, ESTELA, IMPACTO, METAL, POLVO, PERFECTA, REPLICA, PULSO }

const COLORES_TAJO := [Color("#aef9e9"), Color("#8cd4ff"), Color("#ffd188"), Color("#5cf2bd")]
const PAL_POLVO := [Color("#ddc7a1"), Color("#987f68"), Color("#f5dcae")]
const PAL_IMPACTO := [Color("#fff0c2"), Color("#ffc778"), Color("#e9875d")]
const PAL_METAL := [Color("#fffef0"), Color("#ffd04c"), Color("#ff9250")]

var tipo: Tipo
var eje := Vector2.RIGHT
var paso := 0
var alcance := 40.0
var edad := 0.0
var duracion := 0.22
var textura: Texture2D
var pose := Transform2D.IDENTITY
var invertido := false
var particulas: Array[Vector2] = []


func _ready() -> void:
	if tipo in [Tipo.IMPACTO, Tipo.METAL, Tipo.POLVO]:
		var cantidad := 11 if tipo == Tipo.METAL else 7
		for indice in cantidad:
			var angulo := (float(indice) / cantidad - 0.5) * (TAU if tipo == Tipo.IMPACTO else 2.6)
			particulas.append(eje.rotated(angulo + randf_range(-0.14, 0.14)) * randf_range(22.0, 108.0))


func _physics_process(delta: float) -> void:
	edad += delta
	if edad >= duracion:
		queue_free()
	else:
		queue_redraw()


func _draw() -> void:
	var progreso := clampf(edad / duracion, 0.0, 1.0)
	match tipo:
		Tipo.TAJO:
			_dibujar_tajo(progreso)
		Tipo.PERFECTA:
			var radio := lerpf(9.0, 31.0, 1.0 - pow(1.0 - progreso, 2))
			for i in 4:
				var inicio := eje.angle() + i * PI / 2.0 + progreso * 0.45
				draw_arc(Vector2.ZERO, radio, inicio, inicio + 0.95, 8, Color(0.50, 1.0, 0.90, 1.0 - progreso), 2.0)
				var brillo := (Vector2.from_angle(inicio) * radio).round()
				draw_rect(Rect2(brillo, Vector2(3, 3)), Color(1.0, 1.0, 0.86, 1.0 - progreso))
		Tipo.REPLICA:
			var punta := eje * alcance * lerpf(0.62, 1.0, progreso)
			var base := eje * lerpf(-7.0, alcance * 0.84, progreso)
			var lado := eje.orthogonal() * 3.0 * (1.0 - progreso)
			draw_colored_polygon(PackedVector2Array([base + lado, punta, base - lado]), Color(0.8, 1.0, 0.95, 1.0 - progreso))
		Tipo.PULSO:
			_dibujar_pulso(progreso)
		Tipo.ESTELA:
			var tamano := textura.get_size()
			var dibujo := pose
			if invertido:
				dibujo.x = -dibujo.x
			draw_set_transform_matrix(dibujo)
			draw_texture_rect(textura, Rect2(-tamano * 0.5, tamano), false, Color(0.31, 0.91, 0.83, 0.28 * (1.0 - progreso)))
		_:
			_dibujar_particulas(progreso)


func _dibujar_tajo(progreso: float) -> void:
	var color: Color = COLORES_TAJO[paso]
	var sentido := -1.0 if paso == 1 else 1.0
	var apertura := deg_to_rad([72.0, 88.0, 110.0, 64.0][paso])
	var inicio := eje.angle() + sentido * lerpf(-apertura * 0.68, apertura * 0.60, progreso)
	var largo := apertura * (0.68 + 0.32 * sin(progreso * PI))
	var radio := alcance - 7.0 + progreso * 4.0
	for capa in 2:
		var borde := PackedVector2Array()
		var centro := PackedVector2Array()
		for segmento in 9:
			var fraccion := segmento / 8.0
			var angulo := inicio - sentido * largo * fraccion
			var vector := Vector2.from_angle(angulo)
			var grosor := 1.8 + sin(fraccion * PI) * (7.0 if paso == 2 else 4.6)
			borde.append((vector * (radio - capa)).round())
			centro.insert(0, (vector * (radio - grosor * (1.0 if capa == 0 else 0.36) - capa)).round())
		borde.append_array(centro)
		var tinta := color if capa == 0 else color.lerp(Color.WHITE, 0.78)
		tinta.a = (1.0 - progreso) * (0.56 if capa == 0 else 0.90)
		if progreso < 0.94:
			draw_colored_polygon(borde, tinta)


func _dibujar_particulas(progreso: float) -> void:
	var colores := PAL_IMPACTO
	if tipo == Tipo.POLVO:
		colores = PAL_POLVO
	elif tipo == Tipo.METAL:
		colores = PAL_METAL
		if progreso < 0.23:
			draw_rect(Rect2(-5, -1, 11, 3), Color("#fff8c0"))
			draw_rect(Rect2(-1, -5, 3, 11), Color("#fff8c0"))
	for indice in particulas.size():
		var velocidad := particulas[indice]
		var punto := (velocidad * edad + Vector2.DOWN * edad * edad * 88.0).round()
		var color: Color = colores[indice % colores.size()]
		color.a = (1.0 - progreso) * 0.94
		if tipo == Tipo.METAL and progreso < 0.65:
			draw_line(punto, (punto - velocidad.normalized() * lerpf(8.0, 2.0, progreso)).round(), color, 2.0)
		else:
			var tamano := 2.0 if indice % 3 else 3.0
			draw_rect(Rect2(punto, Vector2.ONE * tamano), color)


func _dibujar_pulso(progreso: float) -> void:
	var radio := alcance * (0.30 + 0.70 * (1.0 - pow(1.0 - progreso, 3)))
	var cian := Color(0.44, 0.98, 0.92, 1.0 - progreso)
	var violeta := Color(0.66, 0.56, 1.0, 0.84 * (1.0 - progreso))
	for i in 8:
		var angulo := i * TAU / 8.0
		var inicio := angulo + progreso * 0.49
		draw_arc(Vector2.ZERO, radio, inicio, inicio + 0.62, 8, cian, 2.0)
		draw_arc(Vector2.ZERO, radio * 0.83, inicio - 0.19, inicio + 0.28, 7, violeta, 2.0)
		var rayo := Vector2.from_angle(angulo)
		var punta := (rayo * (radio + 5.0)).round()
		draw_line(punta - rayo * lerpf(14.0, 2.0, progreso), punta, Color(1.0, 0.95, 0.78, 1.0 - progreso), 2.0)
