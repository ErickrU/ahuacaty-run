extends Node
# Prueba de conexión a un servidor dedicado REAL (otro proceso u otra máquina):
# entra a la sala con el autoload Red, espera a estar registrado, comprueba que
# una clave equivocada se rechaza, se despide y sale con código 0 (ok) o 1.
#
#   godot --headless --path . res://capturas/probar_servidor.tscn -- servidor=127.0.0.1:7777 clave=guacamole
#
# Sirve para verificar el servidor de AWS desde casa sin abrir el juego.
const ESPERA := 8.0

var servidor := "127.0.0.1"
var puerto := Red.PUERTO_POR_DEFECTO
var clave := ""
var fallos := 0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("servidor="):
			var partes := a.trim_prefix("servidor=").rsplit(":", true, 1)
			servidor = partes[0]
			if partes.size() == 2:
				puerto = int(partes[1])
		elif a.begins_with("clave="):
			clave = a.trim_prefix("clave=")
	print("Probando %s:%d (%s)" % [servidor, puerto, "con clave" if clave != "" else "sin clave"])

	# 1) Con la clave buena: entrar y quedar registrado
	Red.conectar(servidor, puerto, "Probador", clave)
	var ok := await _esperar(func() -> bool: return Red.en_linea() and Red.jugadores.has(Red.mi_id))
	_comprobar(ok, "entra a la sala y queda registrado (id %d, %d jugador(es): %s)" % [Red.mi_id, Red.jugadores.size(), _nombres()])
	_comprobar(Red.jugadores.get(Red.mi_id, {}).get("nombre", "") == "Probador", "el servidor guarda el nombre")
	var anfitrion := Red.soy_anfitrion()
	print("       %s" % ("soy el anfitrión (la sala estaba vacía)" if anfitrion else "hay otro anfitrión: la sala ya tenía gente"))
	Red.desconectar()
	await get_tree().create_timer(0.5).timeout

	# 2) Con clave equivocada (solo si el servidor tiene clave): debe rechazar
	if clave != "":
		Red.conectar(servidor, puerto, "Intruso", clave + "x")
		var rechazado := await _esperar(func() -> bool: return Red.conexion == Red.Conexion.DESCONECTADO and Red.ultimo_motivo != "")
		_comprobar(rechazado and "clave" in Red.ultimo_motivo.to_lower(), "con clave equivocada el servidor rechaza (%s)" % Red.ultimo_motivo)
		await get_tree().create_timer(0.3).timeout

	print("=== PRUEBAS DEL SERVIDOR: %s ===" % ("OK" if fallos == 0 else "%d fallo(s)" % fallos))
	get_tree().quit(0 if fallos == 0 else 1)


func _esperar(condicion: Callable) -> bool:
	var t := 0.0
	while t < ESPERA:
		if condicion.call():
			return true
		await get_tree().process_frame
		t += get_process_delta_time()
	return false


func _comprobar(condicion: bool, texto: String) -> void:
	if condicion:
		print("  ok   ", texto)
	else:
		fallos += 1
		print("  FALLO ", texto)


func _nombres() -> String:
	var lista: PackedStringArray = []
	for id in Red.jugadores:
		lista.append(str(Red.jugadores[id].nombre))
	return ", ".join(lista)
