extends Control

const FUENTE := preload("res://Assets/Fonts/DejaVuSerif-Bold.ttf")
const ICONOS := preload("res://Assets/UI/HUD/habilidades.png")
enum Casilla { TAJO, GUARDIA, ESQUIVA, PULSO }
const NOMBRES := ["Tajo", "Guardia", "Esquiva", "Pulso"]
const TECLAS := ["Izq.", "Der.", "Espacio", "Q"]
const ACENTOS := [Color("#f4be79"), Color("#9fd4ea"), Color("#9ae8cc"), Color("#dfb9ff")]
const TINTA := Color("#131b26")
const TEXTO := Color("#faeed6")
const METAL := Color("#a98552")
const ANCHO_CASILLA := 51

@onready var jugador = get_node("../../../Jugador")


func _process(_delta: float) -> void:
	visible = (jugador.espada_equipada and jugador.estado != jugador.Estado.CAMBIANDO_ESPADA
		and jugador.vida_actual > 0.0 and not get_tree().paused and not Global.hay_dialogo_activo())
	if visible:
		queue_redraw()


func _draw() -> void:
	if not is_instance_valid(jugador):
		return
	_marco()
	for indice in NOMBRES.size():
		_casilla(indice)


func _marco() -> void:
	# Bisel escalonado que conserva bordes nítidos a la escala del mapa.
	var borde := PackedVector2Array([
		Vector2(0, 12), Vector2(6, 6), Vector2(72, 6), Vector2(76, 3),
		Vector2(146, 3), Vector2(150, 6), Vector2(216, 6), Vector2(222, 12),
		Vector2(222, 54), Vector2(215, 62), Vector2(7, 62), Vector2(0, 54)
	])
	draw_colored_polygon(borde, Color("#17232c"))
	borde.append(borde[0])
	draw_polyline(borde, TINTA, 3.0)
	draw_polyline(borde, METAL, 1.0)
	draw_line(Vector2(6, 8), Vector2(70, 8), Color("#e8c78a"))
	draw_line(Vector2(152, 8), Vector2(216, 8), Color("#e8c78a"))
	draw_line(Vector2(8, 60), Vector2(214, 60), Color("#655638"))
	for x in [3, 218]:
		draw_rect(Rect2(x - 1, 30, 3, 5), METAL)
		draw_rect(Rect2(x, 31, 1, 2), Color("#fae1a4"))


func _casilla(indice: int) -> void:
	var x := 9 + indice * ANCHO_CASILLA
	var icono := Rect2(x + 9, 10, 32, 32)
	var titulo: String = NOMBRES[indice]
	var tecla: String = TECLAS[indice]
	var acento: Color = ACENTOS[indice]
	var disponible := true
	var activa := false
	var progreso := 0.0
	var medidor := false
	var cifra := ""

	match indice:
		Casilla.TAJO:
			if jugador.ventana_replica > 0.0:
				titulo = "Contra" if jugador.respuesta_de_guardia else "Réplica"
				activa = true
				medidor = true
				progreso = jugador.ventana_replica / jugador.VENTANA_REPLICA
			else:
				activa = jugador.estado == jugador.Estado.ATAQUE
		Casilla.GUARDIA:
			activa = jugador.estado == jugador.Estado.GUARDIA
		Casilla.ESQUIVA:
			progreso = clampf(1.0 - jugador.recarga / jugador.RECARGA_ESQUIVA, 0.0, 1.0)
			disponible = jugador.recarga <= 0.0
			activa = jugador.estado == jugador.Estado.ESQUIVA
			if not disponible:
				medidor = true
				cifra = ("%.1f" % (ceilf(jugador.recarga * 10.0) / 10.0)).replace(".", ",")
		Casilla.PULSO:
			progreso = jugador.energia / 100.0
			medidor = true
			disponible = jugador.energia == 100
			activa = disponible or jugador.estado == jugador.Estado.PULSO
			if progreso > 0.0 and progreso < 1.0:
				cifra = "%d%%" % jugador.energia

	var marco := acento if activa else Color("#917952")
	draw_rect(icono.grow(2), TINTA)
	draw_rect(icono.grow(1), marco)
	var tinta := Color.WHITE if disponible or activa else Color("#acafba")
	draw_texture_rect_region(ICONOS, icono, Rect2(indice * 32, 0, 32, 32), tinta)
	if indice == Casilla.ESQUIVA and not disponible:
		draw_rect(Rect2(icono.position, Vector2(32, ceilf(32 * (1.0 - progreso)))), Color("#101827bd"))
	if activa:
		draw_line(icono.position, icono.position + Vector2(12, 0), Color("#fff5d5"))
	if not cifra.is_empty():
		_texto(Vector2(x, 30), cifra, ANCHO_CASILLA, 11, Color.WHITE)
	var ancho_tecla := maxi(13, ceili(FUENTE.get_string_size(tecla, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x) + 5)
	var caja := Rect2(x + 44 - ancho_tecla, 34, ancho_tecla, 10)
	draw_rect(caja.grow(1), TINTA)
	draw_rect(caja, Color("#293441"))
	draw_line(caja.position, caja.position + Vector2(caja.size.x - 1, 0), marco)
	draw_string(FUENTE, caja.position + Vector2(0, 8), tecla, HORIZONTAL_ALIGNMENT_CENTER, ancho_tecla, 8, TEXTO)
	_texto(Vector2(x, 55), titulo, ANCHO_CASILLA, 10, acento if activa else TEXTO)
	if medidor:
		draw_rect(Rect2(x + 9, 57, 32, 2), Color("#42505c"))
		var ancho := roundf(32 * clampf(progreso, 0.0, 1.0))
		if ancho > 0:
			draw_rect(Rect2(x + 9, 57, ancho, 2), acento)
	elif indice == Casilla.TAJO:
		for i in 3:
			draw_rect(Rect2(x + 14 + i * 8, 57, 6, 2), acento if i < jugador.combo else Color("#52606a"))


func _texto(base: Vector2, valor: String, ancho: int, puntos: int, color: Color) -> void:
	draw_string_outline(FUENTE, base, valor, HORIZONTAL_ALIGNMENT_CENTER, ancho, puntos, 3, TINTA)
	draw_string(FUENTE, base, valor, HORIZONTAL_ALIGNMENT_CENTER, ancho, puntos, color)
