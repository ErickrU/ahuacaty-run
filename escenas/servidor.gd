extends Control
# Pantalla del servidor dedicado (escenas/servidor.tscn). Red ya abrió el
# servidor (al arrancar con «-- servidor»); aquí solo se muestran el estado y
# el registro de eventos. En el servidor de AWS corre sin ventana (--headless)
# y el registro sale por la consola / journalctl.
#
#   godot --headless --path . -- servidor puerto=7777 escuchar=* clave=lo-que-sea
@onready var titulo: Label = $Columna/Titulo
@onready var estado: Label = $Columna/Estado
@onready var registro: RichTextLabel = $Columna/Registro

var _lineas: PackedStringArray = []


func _ready() -> void:
	Red.registro.connect(_anadir)
	Red.jugadores_cambiados.connect(_refrescar)
	if not Red.es_servidor:
		# Escena abierta a mano (F6): abre el servidor en esta máquina, solo loopback
		var error := Red.iniciar_servidor(Red.PUERTO_POR_DEFECTO)
		if error != OK:
			_anadir("No se pudo abrir el puerto %d (error %d)" % [Red.PUERTO_POR_DEFECTO, error])
	_refrescar()


func _refrescar() -> void:
	var nombres: PackedStringArray = []
	for id in Red.jugadores:
		nombres.append(str(Red.jugadores[id].nombre) + (" (anfitrión)" if id == Red.anfitrion else ""))
	var estados := ["lobby", "cargando nivel", "carrera"]
	estado.text = "Estado: %s · Nivel %d · Jugadores (%d): %s" % [estados[Red.estado], Red.nivel_indice + 1,
		Red.jugadores.size(), ", ".join(nombres) if not nombres.is_empty() else "ninguno"]


func _anadir(texto: String) -> void:
	_lineas.append("%s  %s" % [Time.get_time_string_from_system(), texto])
	if _lineas.size() > 200:
		_lineas.remove_at(0)
	registro.text = "\n".join(_lineas)
	_refrescar()
