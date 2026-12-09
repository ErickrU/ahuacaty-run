extends Node
# Autoload «Ajustes»: las opciones del jugador, guardadas en user://ajustes.cfg
# y aplicadas al arrancar y cada vez que cambian desde el panel de ajustes
# (ajustes_panel.gd, que se abre desde el menú principal y desde la pausa).
#
#   Ajustes.volumen_musica = 0.5; Ajustes.aplicar(); Ajustes.guardar()
#
# - Volumen de música y de efectos: dos buses de audio («Musica» y «Efectos»)
#   creados aquí al arrancar; sfx.gd manda cada reproductor a su bus, así los
#   volúmenes que ya usa el juego (bajar la música en pausa, etc.) no cambian.
# - Sensibilidad e inversión de la cámara: las lee jugador.gd al mover el ratón.
# - Pantalla completa: cambia el modo de la ventana.
# - Calidad gráfica: altura máxima del render 3D (graficos.gd).
const RUTA := "user://ajustes.cfg"
const SECCION := "ajustes"
const TAMANO_VENTANA := Vector2i(1600, 900)
const CALIDADES := [
	{"nombre": "Alta", "detalle": "resolución nativa", "altura": 100000.0},
	{"nombre": "Media", "detalle": "3D hasta 1440p", "altura": 1440.0},
	{"nombre": "Baja", "detalle": "3D hasta 1080p", "altura": 1080.0},
]
const SENSIBILIDAD_MINIMA := 0.3
const SENSIBILIDAD_MAXIMA := 2.0

signal cambiado

var volumen_musica := 1.0          # 0..1 (1 = como está hecho el juego)
var volumen_efectos := 1.0         # 0..1
var sensibilidad := 1.0            # multiplicador de la sensibilidad del ratón
var invertir_camara := false       # invierte el eje vertical de la cámara
var pantalla_completa := true      # se toma del modo de ventana al arrancar
var calidad := 1                   # índice en CALIDADES (Media = 1440p, lo de siempre)
var nombre_jugador := ""           # para las carreras en línea
var direccion_servidor := ""       # último servidor al que se conectó ("host:puerto")

var _por_defecto: Dictionary = {}


func _ready() -> void:
	_crear_buses()
	pantalla_completa = _pantalla_completa_del_proyecto()
	_por_defecto = valores()
	cargar()
	aplicar(false)
	# Solo si el jugador cambió el modo de ventana se toca al arrancar, y un poco
	# después: en macOS la ventana todavía está entrando en pantalla completa y
	# el cambio se perdería (o la sacaría de ella).
	if pantalla_completa != bool(_por_defecto.pantalla_completa):
		await get_tree().create_timer(0.5).timeout
		_aplicar_ventana()


# ---------- valores ----------

func valores() -> Dictionary:
	return {
		"volumen_musica": volumen_musica, "volumen_efectos": volumen_efectos,
		"sensibilidad": sensibilidad, "invertir_camara": invertir_camara,
		"pantalla_completa": pantalla_completa, "calidad": calidad,
		"nombre_jugador": nombre_jugador, "direccion_servidor": direccion_servidor,
	}


func poner(dic: Dictionary) -> void:
	volumen_musica = clampf(float(dic.get("volumen_musica", volumen_musica)), 0.0, 1.0)
	volumen_efectos = clampf(float(dic.get("volumen_efectos", volumen_efectos)), 0.0, 1.0)
	sensibilidad = clampf(float(dic.get("sensibilidad", sensibilidad)), SENSIBILIDAD_MINIMA, SENSIBILIDAD_MAXIMA)
	invertir_camara = bool(dic.get("invertir_camara", invertir_camara))
	pantalla_completa = bool(dic.get("pantalla_completa", pantalla_completa))
	calidad = clampi(int(dic.get("calidad", calidad)), 0, CALIDADES.size() - 1)
	nombre_jugador = str(dic.get("nombre_jugador", nombre_jugador)).left(16)
	direccion_servidor = str(dic.get("direccion_servidor", direccion_servidor)).left(64)


# ---------- disco ----------

func cargar() -> void:
	var config := ConfigFile.new()
	if config.load(RUTA) != OK or not config.has_section(SECCION):
		return
	var dic := {}
	for clave in config.get_section_keys(SECCION):
		dic[clave] = config.get_value(SECCION, clave)
	poner(dic)


func guardar() -> void:
	var config := ConfigFile.new()
	var dic := valores()
	for clave in dic:
		config.set_value(SECCION, clave, dic[clave])
	var error := config.save(RUTA)
	if error != OK:
		push_warning("Ajustes: no se pudo guardar %s (error %d)" % [RUTA, error])


# ---------- aplicar ----------

func aplicar(ventana: bool = true) -> void:
	_volumen_bus("Musica", volumen_musica)
	_volumen_bus("Efectos", volumen_efectos)
	var graficos := get_node_or_null("/root/Graficos")
	if graficos != null and graficos.has_method("limitar_altura"):
		graficos.limitar_altura(float(CALIDADES[calidad].altura))
	if ventana:
		_aplicar_ventana()
	cambiado.emit()


func _aplicar_ventana() -> void:
	if pantalla_completa == _ventana_en_pantalla_completa():
		return
	if pantalla_completa:
		# Exclusiva y no la «normal»: en macOS, tras salir de pantalla completa,
		# volver con WINDOW_MODE_FULLSCREEN deja la ventana del tamaño que tenía.
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(TAMANO_VENTANA)
		_centrar_ventana() # sin esperar: se centra cuando acabe la animación


# Centra la ventana en la pantalla donde está. Se hace un poco después de salir
# de pantalla completa: moverla durante la animación de macOS la deja en un
# estado raro (luego no vuelve a entrar en pantalla completa). Las coordenadas
# son globales, así que hay que sumar el origen de la pantalla (con varios
# monitores no es (0, 0)).
func _centrar_ventana() -> void:
	await get_tree().create_timer(1.2).timeout
	if _ventana_en_pantalla_completa() or not is_inside_tree():
		return
	var pantalla := DisplayServer.window_get_current_screen()
	var tam := DisplayServer.window_get_size()
	DisplayServer.window_set_position(DisplayServer.screen_get_position(pantalla) + (DisplayServer.screen_get_size(pantalla) - tam) / 2)


func descripcion_calidad(indice: int = -1) -> String:
	var c: Dictionary = CALIDADES[calidad if indice < 0 else clampi(indice, 0, CALIDADES.size() - 1)]
	return "%s · %s" % [c.nombre, c.detalle]


# ---------- buses de audio ----------

func _crear_buses() -> void:
	for nombre in ["Musica", "Efectos"]:
		if AudioServer.get_bus_index(nombre) == -1:
			var indice := AudioServer.bus_count
			AudioServer.add_bus(indice)
			AudioServer.set_bus_name(indice, nombre)
			AudioServer.set_bus_send(indice, "Master")


func _volumen_bus(nombre: String, lineal: float) -> void:
	var indice := AudioServer.get_bus_index(nombre)
	if indice == -1:
		return
	AudioServer.set_bus_mute(indice, lineal <= 0.001)
	AudioServer.set_bus_volume_db(indice, linear_to_db(maxf(lineal, 0.001)))


# Lo que dice project.godot (display/window/size/mode): 3 y 4 son pantalla completa.
func _pantalla_completa_del_proyecto() -> bool:
	var modo := int(ProjectSettings.get_setting("display/window/size/mode", DisplayServer.WINDOW_MODE_WINDOWED))
	return modo == DisplayServer.WINDOW_MODE_FULLSCREEN or modo == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN


func _ventana_en_pantalla_completa() -> bool:
	var modo := DisplayServer.window_get_mode()
	return modo == DisplayServer.WINDOW_MODE_FULLSCREEN or modo == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
