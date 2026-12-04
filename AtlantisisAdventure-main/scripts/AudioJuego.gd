extends Node

const ARCHIVO := "user://opciones_audio.cfg"
var volumenes := {"Master": 0.8, "Musica": 0.6, "Efectos": 0.85}
var musica: AudioStreamPlayer
var guardar_pendiente: Timer

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for nombre in ["Musica", "Efectos"]:
		if AudioServer.get_bus_index(nombre) == -1:
			AudioServer.add_bus()
			var indice := AudioServer.bus_count - 1
			AudioServer.set_bus_name(indice, nombre)
			AudioServer.set_bus_send(indice, "Master")
	var config := ConfigFile.new()
	if config.load(ARCHIVO) == OK:
		for nombre in volumenes:
			var valor = config.get_value("audio", nombre, volumenes[nombre])
			if (valor is float or valor is int) and is_finite(float(valor)):
				volumenes[nombre] = clampf(float(valor), 0.0, 1.0)
	for nombre in volumenes:
		_aplicar_volumen(nombre)
	guardar_pendiente = Timer.new()
	guardar_pendiente.one_shot = true
	guardar_pendiente.wait_time = 0.35
	add_child(guardar_pendiente)
	guardar_pendiente.timeout.connect(guardar)
	musica = AudioStreamPlayer.new()
	musica.bus = "Musica"
	musica.volume_db = -8.0
	add_child(musica)
	get_tree().scene_changed.connect(_al_cambiar_escena)

func ajustar_volumen(nombre: String, valor: float) -> void:
	volumenes[nombre] = clampf(valor, 0.0, 1.0)
	_aplicar_volumen(nombre)
	guardar_pendiente.start()

func _aplicar_volumen(nombre: String) -> void:
	var indice := AudioServer.get_bus_index(nombre)
	var valor: float = volumenes[nombre]
	AudioServer.set_bus_mute(indice, valor <= 0.0)
	AudioServer.set_bus_volume_db(indice, linear_to_db(maxf(valor, 0.0001)))

func guardar() -> void:
	var config := ConfigFile.new()
	for nombre in volumenes:
		config.set_value("audio", nombre, volumenes[nombre])
	if config.save(ARCHIVO) != OK:
		push_warning("No se pudo guardar el volumen de audio.")

func _al_cambiar_escena() -> void:
	var escena := get_tree().current_scene
	if not escena:
		return
	if escena.scene_file_path in ["res://escenas/Menu.tscn", "res://escenas/MenuNiveles.tscn"]:
		_reproducir("res://Assets/Sonidos/Musica/inicio_bosque.ogg", true)
	elif escena.scene_file_path == "res://escenas/Mundo.tscn":
		_reproducir("res://Assets/Sonidos/Musica/Medieval.wav", true)

func derrota() -> void:
	_reproducir("res://Assets/Sonidos/Musica/derrota_suave.ogg", false)

func _reproducir(ruta: String, bucle: bool) -> void:
	if musica.stream and musica.stream.get_meta("ruta_original", "") == ruta and musica.playing:
		return
	var stream = load(ruta).duplicate()
	var comienzo := 2.35 if ruta.ends_with("Medieval.wav") else 0.0
	if stream is AudioStreamOggVorbis:
		stream.loop = bucle
	elif stream is AudioStreamWAV:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD if bucle else AudioStreamWAV.LOOP_DISABLED
		stream.loop_begin = int(comienzo * stream.mix_rate)
		stream.loop_end = int(stream.get_length() * stream.mix_rate)
	stream.set_meta("ruta_original", ruta)
	musica.stream = stream
	# El archivo del nivel tiene un nivel de grabación mayor que las melodías nuevas.
	musica.volume_db = -18.0 if ruta.ends_with("Medieval.wav") else -8.0
	musica.play(comienzo)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		guardar()
