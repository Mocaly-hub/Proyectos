extends CanvasLayer

var cambiando := false
@onready var opciones: CanvasLayer = $Opciones
@onready var muerte: Control = get_node_or_null("../Interfaz/PantallaMuerte")

func _ready() -> void:
	visible = false
	if muerte:
		muerte.visibility_changed.connect(_al_mostrar_derrota)

func _input(event: InputEvent) -> void:
	if opciones.visible or cambiando or Global.hay_dialogo_activo() or (muerte and muerte.visible):
		return
	if event.is_action_pressed("ui_cancel") and not event.is_echo():
		get_viewport().set_input_as_handled()
		if visible:
			_on_continuar_pressed()
		else:
			visible = true
			get_tree().paused = true
			$VBoxContainer/Continuar.grab_focus()

func _al_mostrar_derrota() -> void:
	if muerte.visible:
		visible = false
		muerte.get_node("BotonReiniciar").grab_focus()
		AudioJuego.derrota()

func _confirmar() -> void:
	cambiando = true
	$Confirmar.play()
	await $Confirmar.finished

func _on_continuar_pressed() -> void:
	if cambiando:
		return
	await _confirmar()
	visible = false
	get_tree().paused = false
	$VBoxContainer/Continuar.release_focus()
	cambiando = false

func _on_menu_pressed() -> void:
	if cambiando:
		return
	await _confirmar()
	get_tree().paused = false
	get_tree().change_scene_to_file("res://escenas/Menu.tscn")

func _on_salir_pressed() -> void:
	if cambiando:
		return
	await _confirmar()
	get_tree().quit()

func _on_opciones_pressed() -> void:
	if cambiando:
		return
	await _confirmar()
	opciones.abrir()
	cambiando = false

func _on_boton_reiniciar_pressed() -> void:
	if cambiando:
		return
	await _confirmar()
	get_tree().paused = false
	Global.reset_monedas_nivel()
	get_tree().reload_current_scene()

func _on_boton_menu_pressed() -> void:
	_on_menu_pressed()

func _on_boton_trivia_pressed() -> void:
	if Global.hay_dialogo_activo():
		return
	Global.ocultar_boton_trivia()
	Global.fallos = 0
	Global.congelar_juego()
	Global.mostrar_dialogo("pregunta_1")
