extends Button

var flecha: TextureRect
var sonido: AudioStreamPlayer

func _ready() -> void:
	sonido = AudioStreamPlayer.new()
	sonido.stream = preload("res://Assets/Sonidos/ui_mover.wav")
	sonido.volume_db = -14.0
	sonido.bus = "Efectos"
	add_child(sonido)
	flecha = TextureRect.new()
	flecha.texture = preload("res://Assets/UI/MenusPausaYDerrota/flecha_seleccion.png")
	flecha.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flecha.position = Vector2(8, 10)
	flecha.hide()
	add_child(flecha)
	mouse_entered.connect(grab_focus)
	focus_entered.connect(_seleccionar)
	focus_exited.connect(func(): flecha.hide())

func _seleccionar() -> void:
	flecha.show()
	sonido.play()
