extends CanvasLayer

signal cerrado
var foco_anterior: Control
var cerrando := false
const BUSES := ["Master", "Musica", "Efectos"]

func _ready() -> void:
	visible = false
	for nombre in BUSES:
		var slider: HSlider = get_node("Panel/" + nombre)
		slider.value = AudioJuego.volumenes[nombre] * 100.0
		_actualizar_texto(nombre, slider.value)
		slider.value_changed.connect(_cambiar.bind(nombre))
	$Panel/Volver.pressed.connect(cerrar)

func abrir() -> void:
	foco_anterior = get_viewport().gui_get_focus_owner()
	cerrando = false
	visible = true
	$Panel/Master.grab_focus()

func _unhandled_input(event: InputEvent) -> void:
	if visible and not cerrando and event.is_action_pressed("ui_cancel") and not event.is_echo():
		get_viewport().set_input_as_handled()
		cerrar()

func _cambiar(valor: float, nombre: String) -> void:
	AudioJuego.ajustar_volumen(nombre, valor / 100.0)
	_actualizar_texto(nombre, valor)

func _actualizar_texto(nombre: String, valor: float) -> void:
	get_node("Panel/Valor" + nombre).text = str(int(valor)) + "%"

func cerrar() -> void:
	if cerrando:
		return
	cerrando = true
	AudioJuego.guardar()
	$Confirmar.play()
	await $Confirmar.finished
	visible = false
	if is_instance_valid(foco_anterior) and foco_anterior.is_visible_in_tree():
		foco_anterior.grab_focus()
	cerrado.emit()
