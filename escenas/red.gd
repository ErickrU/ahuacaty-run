extends Node
# Autoload «Red»: el multijugador en línea. Un mismo script hace de CLIENTE
# (el autoload /root/Red de cada jugador) y de SERVIDOR (el proceso dedicado en
# AWS, o una copia de este script colgada en /root/ServidorLocal cuando alguien
# «crea una sala en esta compu»). El papel lo fija es_servidor.
#
# Modelo «fantasmas»: cada jugador corre el nivel completo en su máquina
# (física, villanos, mecanismos) y solo comparte con el servidor su posición,
# giro y estado 20 veces por segundo; el servidor se la reenvía a los demás,
# que lo pintan como un Ahuacaty de otro color sin colisión (fantasma.gd).
# El servidor lleva la sala: quién está, quién es el anfitrión, qué nivel se
# eligió, la salida sincronizada y el orden de llegada. No simula el juego.
#
# Protocolo (todo son RPC sobre ENet/UDP; los «_» son los que viajan):
#   cliente → servidor: _registrar, _elegir_nivel, _empezar, _listo_para_salir,
#                       _estado_jugador (sin fiabilidad, 20 Hz), _llegue, _abandono
#   servidor → cliente: _bienvenida, _rechazado, _lista, _jugador_salio,
#                       _empezar_carrera, _salida, _estado_remoto, _puesto, _resultados
#
# Seguridad: el servidor escucha por defecto solo en 127.0.0.1 (pruebas y sala
# local); abrirlo a otras máquinas es una decisión explícita (escuchar=*). Una
# sala puede llevar clave: sin la clave correcta no se entra. Se comprueba la
# versión del protocolo y se acotan nombres y valores que llegan de fuera.
const RUTA_SCRIPT := "res://escenas/red.gd"
const VERSION_PROTOCOLO := 1
const PUERTO_POR_DEFECTO := 7777
const MAX_JUGADORES := 8
const ESCUCHAR_POR_DEFECTO := "127.0.0.1"   # loopback salvo que se pida otra cosa
const CUENTA_ATRAS := 3.0                   # segundos de «3, 2, 1, ¡Ya!»
const ESPERA_CARGA := 12.0                  # s máx. esperando a que todos carguen el nivel
const TIEMPO_EXTRA := 60.0                  # s que se espera a los demás tras la primera llegada
const DURACION_MAXIMA := 600.0              # s máx. de carrera
const ESPERA_REGISTRO := 6.0                # s para registrarse tras conectar, si no se echa
const ESPERA_CONEXION := 6.0                # s para conectar antes de darlo por fallido
const FRAMES_POR_ENVIO := 3                 # a 60 Hz de física → 20 envíos/s
const LONGITUD_NOMBRE := 16
const COLORES: Array[Color] = [
	Color(1.0, 0.45, 0.7), Color(0.4, 0.7, 1.0), Color(0.5, 0.9, 0.55), Color(1.0, 0.85, 0.3),
	Color(1.0, 0.6, 0.3), Color(0.75, 0.55, 1.0), Color(0.45, 0.9, 0.9), Color(0.95, 0.95, 0.95),
]
# Bits del estado que viaja con cada posición
const CAMINANDO := 1
const MUERTO := 2
const CELEBRANDO := 4

const FANTASMA_SCENE := preload("res://escenas/fantasma.tscn")

enum Estado { LOBBY, CARGANDO, CARRERA }
enum Conexion { DESCONECTADO, CONECTANDO, CONECTADO }

signal conexion_cambiada(estado: int, motivo: String)
signal jugadores_cambiados
signal nivel_cambiado(indice: int)
signal salida(segundos: float)
signal puesto_recibido(puesto: int)
signal resultados_recibidos(lista: Array)
signal registro(texto: String)   # línea de log (la escena del servidor las muestra)

var es_servidor := false
var es_principal := false        # true solo en el autoload /root/Red
var conexion: int = Conexion.DESCONECTADO
var estado: int = Estado.LOBBY
var jugadores: Dictionary = {}   # id → {nombre, color, listo, llego, tiempo, puntos, muertes, abandono, puesto}
var anfitrion := 0
var nivel_indice := 0
var mi_id := 0
var mi_nombre := ""
var salida_dada := false
var ultimos_resultados: Array = []
var abrir_lobby_al_volver := false
var ultimo_motivo := ""          # por qué se cortó la conexión (el lobby lo muestra al volver)
var fantasmas: Dictionary = {}   # id → fantasma.gd (solo el cliente principal)

var _clave := ""
var _nombre_pendiente := ""
var _servidor_local: Node
var _contenedor_fantasmas: Node3D
var _frames := 0
var _sin_registrar: Dictionary = {}   # servidor: id → segundos desde que conectó
var _instante_estado := 0.0           # servidor: segundos desde el último cambio de estado
var _primera_llegada := -1.0          # servidor: segundos de carrera cuando llegó el primero
var _cronometro_conexion := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	es_principal = get_path() == ^"/root/Red"
	if es_principal:
		_contenedor_fantasmas = Node3D.new()
		_contenedor_fantasmas.name = "Fantasmas"
		add_child(_contenedor_fantasmas)
		var args := OS.get_cmdline_user_args()
		if "servidor" in args:
			_arrancar_dedicado(args)


func _process(delta: float) -> void:
	if es_servidor:
		_latir_servidor(delta)
	elif conexion == Conexion.CONECTANDO:
		_cronometro_conexion += delta
		if _cronometro_conexion > ESPERA_CONEXION:
			_fallo_conexion("No se pudo conectar con el servidor (no responde)")


# =====================================================================
#  Arranque: servidor dedicado, sala local, conectar, desconectar
# =====================================================================

# «godot --headless --path . -- servidor puerto=7777 clave=xxx escuchar=* max=8»
func _arrancar_dedicado(args: PackedStringArray) -> void:
	var puerto := PUERTO_POR_DEFECTO
	var clave := ""
	var escuchar := ESCUCHAR_POR_DEFECTO
	var maximo := MAX_JUGADORES
	for a in args:
		if a.begins_with("puerto="):
			puerto = int(a.trim_prefix("puerto="))
		elif a.begins_with("clave="):
			clave = a.trim_prefix("clave=")
		elif a.begins_with("escuchar="):
			escuchar = a.trim_prefix("escuchar=")
		elif a.begins_with("max="):
			maximo = clampi(int(a.trim_prefix("max=")), 1, 32)
	if clave == "" and OS.has_environment("AHUACATY_CLAVE"):
		clave = OS.get_environment("AHUACATY_CLAVE")
	var error := iniciar_servidor(puerto, clave, maximo, escuchar)
	if error != OK:
		_log("No se pudo abrir el servidor en el puerto %d (error %d)" % [puerto, error])
		get_tree().quit(1)
		return
	# La escena principal es el menú 3D; en el servidor sobra. Se cambia a la del servidor.
	await get_tree().process_frame
	get_tree().change_scene_to_file("res://escenas/servidor.tscn")


# Abre el servidor. «escuchar»: "127.0.0.1" (solo esta máquina) o "*" (todas las interfaces).
func iniciar_servidor(puerto: int, clave: String = "", maximo: int = MAX_JUGADORES, escuchar: String = ESCUCHAR_POR_DEFECTO) -> Error:
	es_servidor = true
	_clave = clave
	var peer := ENetMultiplayerPeer.new()
	peer.set_bind_ip(escuchar)
	var error := peer.create_server(puerto, maximo)
	if error != OK:
		return error
	multiplayer.multiplayer_peer = peer
	multiplayer.peer_connected.connect(_on_peer_conectado)
	multiplayer.peer_disconnected.connect(_on_peer_desconectado)
	conexion = Conexion.CONECTADO
	_log("Servidor abierto en %s:%d (máx. %d jugadores, %s)" % [escuchar, puerto, maximo, "con clave" if clave != "" else "sin clave"])
	return OK


# Sala en esta misma máquina: un servidor en la rama /root/ServidorLocal (con su
# propia MultiplayerAPI) y este cliente conectado a él. Si permitir_red es
# false solo entra quien juegue en esta computadora.
func crear_sala_local(nombre: String, clave: String = "", permitir_red: bool = false, puerto: int = PUERTO_POR_DEFECTO) -> Error:
	cerrar_sala_local()
	_servidor_local = Node.new()
	_servidor_local.name = "ServidorLocal"
	_servidor_local.process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().root.add_child(_servidor_local)
	var api := SceneMultiplayer.new()
	api.root_path = _servidor_local.get_path()
	get_tree().set_multiplayer(api, _servidor_local.get_path())
	var servidor: Node = load(RUTA_SCRIPT).new()
	servidor.name = "Red"
	_servidor_local.add_child(servidor)
	var error: Error = servidor.iniciar_servidor(puerto, clave, MAX_JUGADORES, "*" if permitir_red else ESCUCHAR_POR_DEFECTO)
	if error != OK:
		cerrar_sala_local()
		return error
	servidor.registro.connect(func(texto: String) -> void: registro.emit("[sala] " + texto))
	return conectar("127.0.0.1", puerto, nombre, clave)


func cerrar_sala_local() -> void:
	if _servidor_local == null or not is_instance_valid(_servidor_local):
		_servidor_local = null
		return
	var servidor := _servidor_local.get_node_or_null("Red")
	if servidor:
		servidor.cerrar()
	get_tree().set_multiplayer(null, _servidor_local.get_path())
	_servidor_local.queue_free()
	_servidor_local = null


func conectar(direccion: String, puerto: int, nombre: String, clave: String = "") -> Error:
	if conexion != Conexion.DESCONECTADO:
		desconectar()
	var peer := ENetMultiplayerPeer.new()
	var error := peer.create_client(direccion, puerto)
	if error != OK:
		return error
	multiplayer.multiplayer_peer = peer
	if not multiplayer.connected_to_server.is_connected(_on_conectado_al_servidor):
		multiplayer.connected_to_server.connect(_on_conectado_al_servidor)
		multiplayer.connection_failed.connect(_on_conexion_fallida)
		multiplayer.server_disconnected.connect(_on_servidor_desconectado)
	_nombre_pendiente = limpiar_nombre(nombre)
	_clave = clave
	_cronometro_conexion = 0.0
	conexion = Conexion.CONECTANDO
	conexion_cambiada.emit(conexion, "Conectando con %s:%d…" % [direccion, puerto])
	return OK


func desconectar(motivo: String = "") -> void:
	cerrar()
	cerrar_sala_local()
	ultimo_motivo = motivo
	conexion = Conexion.DESCONECTADO
	conexion_cambiada.emit(conexion, motivo)


# Cierra la conexión (cliente o servidor) y limpia el estado
func cerrar() -> void:
	if multiplayer.multiplayer_peer != null and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer):
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = null
	jugadores.clear()
	_sin_registrar.clear()
	anfitrion = 0
	mi_id = 0
	estado = Estado.LOBBY
	salida_dada = false
	conexion = Conexion.DESCONECTADO
	_limpiar_fantasmas()
	jugadores_cambiados.emit()


func en_linea() -> bool:
	return es_principal and conexion == Conexion.CONECTADO


func en_carrera() -> bool:
	return en_linea() and estado != Estado.LOBBY


func soy_anfitrion() -> bool:
	return en_linea() and anfitrion == mi_id


func mi_color() -> Color:
	if jugadores.has(mi_id):
		return COLORES[int(jugadores[mi_id].color) % COLORES.size()]
	return Color.WHITE


static func limpiar_nombre(nombre: String) -> String:
	var limpio := ""
	for c in nombre.strip_edges():
		if c.unicode_at(0) >= 32 and c != "\u007f":
			limpio += c
	return limpio.left(LONGITUD_NOMBRE)


# =====================================================================
#  Cliente: lo que manda
# =====================================================================

func elegir_nivel(indice: int) -> void:
	if soy_anfitrion():
		_elegir_nivel.rpc_id(1, indice)


func empezar_carrera() -> void:
	if soy_anfitrion() and estado == Estado.LOBBY:
		_empezar.rpc_id(1)


# El nivel avisa de que ya está en pantalla (nivel.gd, en _ready)
func nivel_listo(_nivel: Node) -> void:
	if not en_carrera():
		return
	if _contenedor_fantasmas:
		_contenedor_fantasmas.visible = true
	if not salida_dada:
		_listo_para_salir.rpc_id(1)


# Lo llama el nivel en cada paso de física: posición, giro del modelo y bits de estado
func enviar_estado(posicion: Vector3, giro: float, bits: int) -> void:
	if not en_carrera():
		return
	_frames += 1
	if _frames % FRAMES_POR_ENVIO == 0:
		_estado_jugador.rpc_id(1, posicion, giro, bits)


func llegue(tiempo: float, puntos: int, muertes: int) -> void:
	if en_carrera():
		_llegue.rpc_id(1, tiempo, puntos, muertes)


func abandonar_carrera() -> void:
	if en_carrera():
		_abandono.rpc_id(1)
	volver_al_lobby()


func volver_al_lobby() -> void:
	_limpiar_fantasmas()
	ultimos_resultados = []
	if en_linea():
		abrir_lobby_al_volver = true
	Partida.ir_al_menu()


# =====================================================================
#  RPC que recibe el SERVIDOR (los manda cualquier cliente)
# =====================================================================

@rpc("any_peer", "call_remote", "reliable")
func _registrar(nombre: String, clave: String, version: int) -> void:
	if not es_servidor:
		return
	var id := multiplayer.get_remote_sender_id()
	_sin_registrar.erase(id)
	if version != VERSION_PROTOCOLO:
		_echar(id, "Tu versión del juego no coincide con la del servidor (protocolo %d, servidor %d)." % [version, VERSION_PROTOCOLO])
		return
	if _clave != "" and clave != _clave:
		_echar(id, "La clave de la sala no es correcta.")
		return
	if jugadores.size() >= MAX_JUGADORES:
		_echar(id, "La sala está llena.")
		return
	var limpio := limpiar_nombre(nombre)
	if limpio == "":
		limpio = "Ahuacaty %d" % id
	jugadores[id] = _jugador_nuevo(limpio, _color_libre())
	if estado != Estado.LOBBY:
		# Llega con una carrera en marcha: mira desde el lobby hasta la siguiente
		jugadores[id].abandono = true
		jugadores[id].listo = true
	if anfitrion == 0 or not jugadores.has(anfitrion):
		anfitrion = id
	_log("%s entró (id %d). Jugadores: %d" % [limpio, id, jugadores.size()])
	_bienvenida.rpc_id(id, id, jugadores, anfitrion, nivel_indice, estado)
	_sincronizar()


@rpc("any_peer", "call_remote", "reliable")
func _elegir_nivel(indice: int) -> void:
	var id := multiplayer.get_remote_sender_id()
	if not es_servidor or id != anfitrion or estado != Estado.LOBBY:
		return
	nivel_indice = clampi(indice, 0, Partida.NIVELES.size() - 1)
	_sincronizar()


@rpc("any_peer", "call_remote", "reliable")
func _empezar() -> void:
	var id := multiplayer.get_remote_sender_id()
	if not es_servidor or id != anfitrion or estado != Estado.LOBBY or jugadores.is_empty():
		return
	for j in jugadores.values():
		j.listo = false
		j.llego = false
		j.abandono = false
		j.tiempo = 0.0
		j.puntos = 0
		j.muertes = 0
		j.puesto = 0
	_cambiar_estado(Estado.CARGANDO)
	_primera_llegada = -1.0
	_log("Empieza la carrera: nivel %d (%s)" % [nivel_indice + 1, Partida.NIVELES[nivel_indice].nombre])
	_empezar_carrera.rpc(nivel_indice)
	_sincronizar()


@rpc("any_peer", "call_remote", "reliable")
func _listo_para_salir() -> void:
	var id := multiplayer.get_remote_sender_id()
	if not es_servidor or estado != Estado.CARGANDO or not jugadores.has(id):
		return
	jugadores[id].listo = true
	for j in jugadores.values():
		if not j.listo:
			return
	_dar_salida()


@rpc("any_peer", "call_remote", "unreliable_ordered", 1)
func _estado_jugador(posicion: Vector3, giro: float, bits: int) -> void:
	var id := multiplayer.get_remote_sender_id()
	if not es_servidor or estado == Estado.LOBBY or not jugadores.has(id):
		return
	for otro in jugadores:
		if otro != id:
			_estado_remoto.rpc_id(otro, id, posicion, giro, bits)


@rpc("any_peer", "call_remote", "reliable")
func _llegue(tiempo: float, puntos: int, muertes: int) -> void:
	var id := multiplayer.get_remote_sender_id()
	if not es_servidor or estado != Estado.CARRERA or not jugadores.has(id):
		return
	var j: Dictionary = jugadores[id]
	if j.llego or j.abandono:
		return
	j.llego = true
	j.tiempo = clampf(tiempo, 0.0, DURACION_MAXIMA)
	j.puntos = maxi(0, puntos)
	j.muertes = maxi(0, muertes)
	var puesto := 0
	for k in jugadores.values():
		if k.llego:
			puesto += 1
	j.puesto = puesto
	if _primera_llegada < 0.0:
		_primera_llegada = _instante_estado
	_log("%s llegó en el puesto %d (%s, %d puntos)" % [j.nombre, puesto, formatear_tiempo(j.tiempo), j.puntos])
	_puesto.rpc_id(id, puesto)
	_sincronizar()
	_comprobar_fin()


@rpc("any_peer", "call_remote", "reliable")
func _abandono() -> void:
	var id := multiplayer.get_remote_sender_id()
	if not es_servidor or estado == Estado.LOBBY or not jugadores.has(id):
		return
	jugadores[id].abandono = true
	jugadores[id].listo = true
	_log("%s abandonó la carrera" % jugadores[id].nombre)
	_jugador_salio.rpc(id)
	_sincronizar()
	if estado == Estado.CARGANDO:
		_comprobar_salida()
	else:
		_comprobar_fin()


# =====================================================================
#  RPC que reciben los CLIENTES (solo los manda el servidor, id 1)
# =====================================================================

@rpc("authority", "call_remote", "reliable")
func _bienvenida(id: int, lista: Dictionary, anfitrion_id: int, indice: int, estado_sala: int) -> void:
	mi_id = id
	mi_nombre = lista[id].nombre if lista.has(id) else _nombre_pendiente
	jugadores = lista
	anfitrion = anfitrion_id
	nivel_indice = indice
	estado = estado_sala
	conexion = Conexion.CONECTADO
	conexion_cambiada.emit(conexion, "Conectado")
	jugadores_cambiados.emit()
	nivel_cambiado.emit(nivel_indice)


@rpc("authority", "call_remote", "reliable")
func _rechazado(motivo: String) -> void:
	desconectar(motivo)


@rpc("authority", "call_remote", "reliable")
func _lista(lista: Dictionary, anfitrion_id: int, indice: int, estado_sala: int) -> void:
	jugadores = lista
	anfitrion = anfitrion_id
	var cambio_nivel := indice != nivel_indice
	nivel_indice = indice
	estado = estado_sala
	for id in fantasmas:
		if jugadores.has(id):
			fantasmas[id].configurar(jugadores[id].nombre, COLORES[int(jugadores[id].color) % COLORES.size()])
	jugadores_cambiados.emit()
	if cambio_nivel:
		nivel_cambiado.emit(nivel_indice)


@rpc("authority", "call_remote", "reliable")
func _jugador_salio(id: int) -> void:
	if fantasmas.has(id):
		fantasmas[id].queue_free()
		fantasmas.erase(id)


@rpc("authority", "call_remote", "reliable")
func _empezar_carrera(indice: int) -> void:
	estado = Estado.CARGANDO
	nivel_indice = indice
	salida_dada = false
	ultimos_resultados = []
	_limpiar_fantasmas()
	if es_principal:
		Partida.jugar_nivel(indice)


@rpc("authority", "call_remote", "reliable")
func _salida(segundos: float) -> void:
	estado = Estado.CARRERA
	salida_dada = true
	salida.emit(segundos)


@rpc("authority", "call_remote", "unreliable_ordered", 1)
func _estado_remoto(id: int, posicion: Vector3, giro: float, bits: int) -> void:
	if not es_principal or estado == Estado.LOBBY or id == mi_id:
		return
	if not fantasmas.has(id):
		var fantasma: Node3D = FANTASMA_SCENE.instantiate()
		_contenedor_fantasmas.add_child(fantasma)
		if jugadores.has(id):
			fantasma.configurar(jugadores[id].nombre, COLORES[int(jugadores[id].color) % COLORES.size()])
		fantasma.global_position = posicion
		fantasmas[id] = fantasma
	fantasmas[id].actualizar(posicion, giro, bits)


@rpc("authority", "call_remote", "reliable")
func _puesto(puesto: int) -> void:
	puesto_recibido.emit(puesto)


@rpc("authority", "call_remote", "reliable")
func _resultados(lista: Array) -> void:
	estado = Estado.LOBBY
	salida_dada = false
	ultimos_resultados = lista
	resultados_recibidos.emit(lista)


# =====================================================================
#  Servidor: sala, salida, fin de carrera
# =====================================================================

func _latir_servidor(delta: float) -> void:
	_instante_estado += delta
	# Quien conecta y no se registra a tiempo, fuera
	for id in _sin_registrar.keys():
		_sin_registrar[id] += delta
		if _sin_registrar[id] > ESPERA_REGISTRO:
			_sin_registrar.erase(id)
			_echar(id, "No te registraste a tiempo.")
	match estado:
		Estado.CARGANDO:
			if _instante_estado > ESPERA_CARGA:
				_dar_salida()
		Estado.CARRERA:
			if _instante_estado > DURACION_MAXIMA:
				_terminar_carrera("tiempo máximo")
			elif _primera_llegada >= 0.0 and _instante_estado - _primera_llegada > TIEMPO_EXTRA:
				_terminar_carrera("tiempo extra agotado")


func _comprobar_salida() -> void:
	for j in jugadores.values():
		if not j.listo:
			return
	_dar_salida()


func _dar_salida() -> void:
	if estado != Estado.CARGANDO:
		return
	_cambiar_estado(Estado.CARRERA)
	_log("¡Salida!")
	_salida.rpc(CUENTA_ATRAS)


func _comprobar_fin() -> void:
	if estado != Estado.CARRERA:
		return
	for j in jugadores.values():
		if not j.llego and not j.abandono:
			return
	_terminar_carrera("todos llegaron")


func _terminar_carrera(motivo: String) -> void:
	if estado != Estado.CARRERA:
		return
	var lista: Array = []
	for id in jugadores:
		var j: Dictionary = jugadores[id]
		lista.append({"id": id, "nombre": j.nombre, "color": j.color, "llego": j.llego and not j.abandono,
			"tiempo": j.tiempo, "puntos": j.puntos, "muertes": j.muertes, "orden": j.puesto})
	# Primero los que llegaron, por orden de llegada (lo que vio el servidor, no el
	# reloj de cada cliente); después los que no, por puntos
	lista.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a.llego != b.llego:
			return a.llego
		if a.llego:
			return a.orden < b.orden
		return a.puntos > b.puntos)
	for i in lista.size():
		lista[i].puesto = i + 1 if lista[i].llego else 0
		lista[i].erase("orden")
	_log("Fin de la carrera (%s)" % motivo)
	_cambiar_estado(Estado.LOBBY)
	_resultados.rpc(lista)
	_sincronizar()


func _cambiar_estado(nuevo: int) -> void:
	estado = nuevo
	_instante_estado = 0.0


func _sincronizar() -> void:
	_lista.rpc(jugadores, anfitrion, nivel_indice, estado)
	jugadores_cambiados.emit()


func _echar(id: int, motivo: String) -> void:
	_log("Rechazado id %d: %s" % [id, motivo])
	_rechazado.rpc_id(id, motivo)
	# Un instante para que el mensaje llegue antes de cortar
	get_tree().create_timer(0.5).timeout.connect(func() -> void:
		if multiplayer.multiplayer_peer is ENetMultiplayerPeer and id in multiplayer.get_peers():
			(multiplayer.multiplayer_peer as ENetMultiplayerPeer).disconnect_peer(id))


func _jugador_nuevo(nombre: String, color: int) -> Dictionary:
	return {"nombre": nombre, "color": color, "listo": false, "llego": false, "abandono": false,
		"tiempo": 0.0, "puntos": 0, "muertes": 0, "puesto": 0}


func _color_libre() -> int:
	for c in COLORES.size():
		var usado := false
		for j in jugadores.values():
			if int(j.color) == c:
				usado = true
				break
		if not usado:
			return c
	return jugadores.size() % COLORES.size()


func _on_peer_conectado(id: int) -> void:
	_sin_registrar[id] = 0.0
	_log("Conexión nueva (id %d), esperando registro" % id)


func _on_peer_desconectado(id: int) -> void:
	_sin_registrar.erase(id)
	if not jugadores.has(id):
		return
	_log("%s se desconectó" % jugadores[id].nombre)
	jugadores.erase(id)
	if anfitrion == id:
		anfitrion = 0
		for otro in jugadores:
			if anfitrion == 0 or otro < anfitrion:
				anfitrion = otro
	_jugador_salio.rpc(id)
	_sincronizar()
	if estado == Estado.CARGANDO:
		_comprobar_salida()
	elif estado == Estado.CARRERA:
		_comprobar_fin()


# =====================================================================
#  Cliente: conexión y fantasmas
# =====================================================================

func _on_conectado_al_servidor() -> void:
	_registrar.rpc_id(1, _nombre_pendiente, _clave, VERSION_PROTOCOLO)


func _on_conexion_fallida() -> void:
	_fallo_conexion("No se pudo conectar con el servidor.")


func _on_servidor_desconectado() -> void:
	var en_partida := es_principal and estado != Estado.LOBBY
	desconectar("Se perdió la conexión con el servidor.")
	if en_partida:
		abrir_lobby_al_volver = true
		Partida.ir_al_menu()


func _fallo_conexion(motivo: String) -> void:
	cerrar()
	cerrar_sala_local()
	conexion_cambiada.emit(Conexion.DESCONECTADO, motivo)


func _limpiar_fantasmas() -> void:
	for f in fantasmas.values():
		if is_instance_valid(f):
			f.queue_free()
	fantasmas.clear()


func _log(texto: String) -> void:
	print("[red] ", texto)
	registro.emit(texto)


static func formatear_tiempo(segundos: float) -> String:
	var minutos := int(segundos / 60.0)
	var segs := int(segundos) % 60
	var centesimas := int((segundos - floorf(segundos)) * 100.0)
	return "%02d:%02d.%02d" % [minutos, segs, centesimas]
