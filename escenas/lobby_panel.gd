extends PanelContainer
# Lobby del multijugador (escenas/lobby_panel.tscn), se abre desde la tarjeta
# «En línea» del menú principal. Dos pantallas:
#   - Desconectado: nombre, servidor (host:puerto), clave de la sala, y los
#     botones «Conectar» y «Crear sala en esta compu» (servidor local).
#   - Conectado: lista de jugadores con su color, el nivel elegido (el
#     anfitrión lo cambia con ◀ ▶), «Empezar carrera» (anfitrión) y «Salir».
# Todo el estado vive en el autoload Red; este panel solo lo pinta y manda órdenes.
const Sfx := preload("res://escenas/sfx.gd")
const FUENTE_NEGRITA := preload("res://fuentes/fredoka_bold.tres")
const COLOR_TITULO := Color(0.6, 0.95, 0.75)
const COLOR_VALOR := Color(1.0, 0.9, 0.3)
const COLOR_TEXTO := Color(1, 1, 1)
const COLOR_SUAVE := Color(0.8, 0.84, 0.9)

signal cerrar

var titulo: Label
var estado_label: Label
# pantalla desconectado
var caja_conexion: VBoxContainer
var campo_nombre: LineEdit
var campo_servidor: LineEdit
var campo_clave: LineEdit
var casilla_red: CheckBox
var boton_conectar: Button
var boton_crear: Button
# pantalla conectado
var caja_sala: VBoxContainer
var lista_jugadores: VBoxContainer
var nivel_label: Label
var nivel_desc: Label
var boton_nivel_menos: Button
var boton_nivel_mas: Button
var boton_empezar: Button
var boton_salir: Button
var boton_volver: Button


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_estilo_panel()
	_construir()
	Red.conexion_cambiada.connect(_on_conexion)
	Red.jugadores_cambiados.connect(_refrescar)
	Red.nivel_cambiado.connect(func(_i: int) -> void: _refrescar())
	_refrescar()
	await get_tree().process_frame
	if Red.en_linea():
		boton_empezar.grab_focus() if Red.soy_anfitrion() else boton_salir.grab_focus()
	else:
		campo_nombre.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pausa") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_on_volver()


# ---------- construcción ----------

func _estilo_panel() -> void:
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = Color(0.09, 0.1, 0.16, 0.94)
	estilo.border_color = COLOR_TITULO
	estilo.set_border_width_all(5)
	estilo.set_corner_radius_all(32)
	estilo.shadow_color = Color(0, 0, 0, 0.35)
	estilo.shadow_size = 12
	estilo.shadow_offset = Vector2(0, 6)
	add_theme_stylebox_override("panel", estilo)


func _construir() -> void:
	custom_minimum_size = Vector2(900, 0)
	var margen := MarginContainer.new()
	margen.name = "Margen"
	for lado in ["left", "right"]:
		margen.add_theme_constant_override("margin_" + lado, 48)
	margen.add_theme_constant_override("margin_top", 30)
	margen.add_theme_constant_override("margin_bottom", 36)
	add_child(margen)
	var columna := VBoxContainer.new()
	columna.name = "Columna"
	columna.add_theme_constant_override("separation", 14)
	margen.add_child(columna)

	titulo = _etiqueta(columna, "Multijugador en línea", 60, COLOR_TITULO, true)
	titulo.add_theme_color_override("font_outline_color", Color.BLACK)
	titulo.add_theme_constant_override("outline_size", 14)
	estado_label = _etiqueta(columna, "", 20, COLOR_SUAVE)
	estado_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	# --- desconectado ---
	caja_conexion = VBoxContainer.new()
	caja_conexion.name = "Conexion"
	caja_conexion.add_theme_constant_override("separation", 12)
	columna.add_child(caja_conexion)
	var filas := GridContainer.new()
	filas.columns = 2
	filas.add_theme_constant_override("h_separation", 22)
	filas.add_theme_constant_override("v_separation", 10)
	caja_conexion.add_child(filas)
	campo_nombre = _fila_campo(filas, "Tu nombre", Ajustes.nombre_jugador, "Ahuacaty", 16)
	campo_servidor = _fila_campo(filas, "Servidor", Ajustes.direccion_servidor, "ip-o-dominio:%d" % Red.PUERTO_POR_DEFECTO, 64)
	campo_clave = _fila_campo(filas, "Clave de la sala", "", "(si la sala tiene)", 32)
	campo_clave.secret = true
	casilla_red = CheckBox.new()
	casilla_red.text = "Al crear la sala, dejar que entren otras computadoras de mi red (abre el puerto %d)" % Red.PUERTO_POR_DEFECTO
	casilla_red.add_theme_font_size_override("font_size", 18)
	casilla_red.button_pressed = false
	caja_conexion.add_child(casilla_red)
	var botones := HBoxContainer.new()
	botones.alignment = BoxContainer.ALIGNMENT_CENTER
	botones.add_theme_constant_override("separation", 20)
	caja_conexion.add_child(botones)
	boton_conectar = _boton(botones, "BotonConectar", "Conectar", _on_conectar, 300)
	boton_crear = _boton(botones, "BotonCrear", "Crear sala en esta compu", _on_crear, 380)

	# --- conectado ---
	caja_sala = VBoxContainer.new()
	caja_sala.name = "Sala"
	caja_sala.add_theme_constant_override("separation", 12)
	columna.add_child(caja_sala)
	var dos := HBoxContainer.new()
	dos.add_theme_constant_override("separation", 36)
	caja_sala.add_child(dos)
	var izquierda := VBoxContainer.new()
	izquierda.custom_minimum_size = Vector2(380, 0)
	izquierda.add_theme_constant_override("separation", 6)
	dos.add_child(izquierda)
	_etiqueta(izquierda, "Jugadores", 28, COLOR_SUAVE, true)
	lista_jugadores = VBoxContainer.new()
	lista_jugadores.name = "Jugadores"
	lista_jugadores.add_theme_constant_override("separation", 4)
	izquierda.add_child(lista_jugadores)
	var derecha := VBoxContainer.new()
	derecha.custom_minimum_size = Vector2(380, 0)
	derecha.add_theme_constant_override("separation", 8)
	dos.add_child(derecha)
	_etiqueta(derecha, "Nivel", 28, COLOR_SUAVE, true)
	var selector := HBoxContainer.new()
	selector.alignment = BoxContainer.ALIGNMENT_CENTER
	selector.add_theme_constant_override("separation", 12)
	derecha.add_child(selector)
	boton_nivel_menos = _boton(selector, "BotonNivelMenos", "◀", _on_nivel.bind(-1), 64)
	nivel_label = _etiqueta(selector, "", 30, COLOR_VALOR, true)
	nivel_label.custom_minimum_size = Vector2(230, 0)
	boton_nivel_mas = _boton(selector, "BotonNivelMas", "▶", _on_nivel.bind(1), 64)
	nivel_desc = _etiqueta(derecha, "", 18, COLOR_SUAVE)
	nivel_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nivel_desc.custom_minimum_size = Vector2(360, 72)
	var botones_sala := HBoxContainer.new()
	botones_sala.alignment = BoxContainer.ALIGNMENT_CENTER
	botones_sala.add_theme_constant_override("separation", 20)
	caja_sala.add_child(botones_sala)
	boton_empezar = _boton(botones_sala, "BotonEmpezar", "Empezar carrera", _on_empezar, 320)
	boton_salir = _boton(botones_sala, "BotonSalir", "Salir de la sala", _on_salir, 260)

	var pie := HBoxContainer.new()
	pie.alignment = BoxContainer.ALIGNMENT_CENTER
	columna.add_child(pie)
	boton_volver = _boton(pie, "BotonVolver", "Volver", _on_volver, 220)


func _fila_campo(filas: GridContainer, nombre: String, valor: String, pista: String, maximo: int) -> LineEdit:
	var etiqueta := Label.new()
	etiqueta.text = nombre
	etiqueta.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	etiqueta.custom_minimum_size = Vector2(230, 0)
	etiqueta.add_theme_font_size_override("font_size", 24)
	filas.add_child(etiqueta)
	var campo := LineEdit.new()
	campo.name = "Campo" + nombre.get_slice(" ", 0)
	campo.text = valor
	campo.placeholder_text = pista
	campo.max_length = maximo
	campo.custom_minimum_size = Vector2(480, 48)
	campo.add_theme_font_size_override("font_size", 22)
	campo.text_submitted.connect(func(_t: String) -> void: _on_conectar())
	filas.add_child(campo)
	return campo


func _etiqueta(padre: Node, texto: String, tamano: int, color: Color, negrita: bool = false) -> Label:
	var etiqueta := Label.new()
	etiqueta.text = texto
	etiqueta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	etiqueta.add_theme_font_size_override("font_size", tamano)
	etiqueta.add_theme_color_override("font_color", color)
	if negrita:
		etiqueta.add_theme_font_override("font", FUENTE_NEGRITA)
	padre.add_child(etiqueta)
	return etiqueta


func _boton(padre: Node, nombre: String, texto: String, al_pulsar: Callable, ancho: float) -> Button:
	var boton := Button.new()
	boton.name = nombre
	boton.text = texto
	boton.custom_minimum_size = Vector2(ancho, 58)
	boton.add_theme_font_size_override("font_size", 24)
	boton.pressed.connect(al_pulsar)
	padre.add_child(boton)
	return boton


# ---------- estado ----------

func _refrescar() -> void:
	var conectado := Red.en_linea()
	var conectando := Red.conexion == Red.Conexion.CONECTANDO
	caja_conexion.visible = not conectado
	caja_sala.visible = conectado
	boton_conectar.disabled = conectando
	boton_crear.disabled = conectando
	if not conectado:
		if not conectando and estado_label.text == "":
			estado_label.text = "Escribe tu nombre y la dirección del servidor, o crea una sala para jugar aquí."
		return
	# Lista de jugadores
	for hijo in lista_jugadores.get_children():
		hijo.queue_free()
	var ids := Red.jugadores.keys()
	ids.sort()
	for id in ids:
		var j: Dictionary = Red.jugadores[id]
		var fila := HBoxContainer.new()
		fila.add_theme_constant_override("separation", 10)
		var punto := ColorRect.new()
		punto.color = Red.COLORES[int(j.color) % Red.COLORES.size()]
		punto.custom_minimum_size = Vector2(22, 22)
		punto.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		fila.add_child(punto)
		var texto := str(j.nombre)
		if id == Red.mi_id:
			texto += "  (tú)"
		if id == Red.anfitrion:
			texto += "  · anfitrión"
		if Red.estado != Red.Estado.LOBBY:
			if j.llego:
				texto += "  · llegó"
			elif j.abandono:
				texto += "  · mirando"
			else:
				texto += "  · corriendo"
		var etiqueta := Label.new()
		etiqueta.text = texto
		etiqueta.add_theme_font_size_override("font_size", 22)
		fila.add_child(etiqueta)
		lista_jugadores.add_child(fila)
	if ids.size() < 2:
		var aviso := Label.new()
		aviso.text = "Pásales la dirección a tus amigos para que entren"
		aviso.add_theme_font_size_override("font_size", 17)
		aviso.add_theme_color_override("font_color", Color(1, 1, 1, 0.6))
		lista_jugadores.add_child(aviso)
	# Nivel
	var n: Dictionary = Partida.nivel(Red.nivel_indice)
	nivel_label.text = "Nivel %d" % int(n.numero)
	nivel_desc.text = "%s\n%s" % [n.nombre, n.descripcion]
	var anfitrion := Red.soy_anfitrion()
	var en_lobby := Red.estado == Red.Estado.LOBBY
	boton_nivel_menos.visible = anfitrion
	boton_nivel_mas.visible = anfitrion
	boton_nivel_menos.disabled = not en_lobby
	boton_nivel_mas.disabled = not en_lobby
	boton_empezar.visible = anfitrion
	boton_empezar.disabled = not en_lobby
	if not en_lobby:
		estado_label.text = "Hay una carrera en marcha; cuando termine podrás jugar la siguiente."
	elif anfitrion:
		estado_label.text = "Eres el anfitrión: elige el nivel y pulsa «Empezar carrera» cuando estén todos."
	else:
		estado_label.text = "Esperando a que %s empiece la carrera…" % str(Red.jugadores.get(Red.anfitrion, {}).get("nombre", "el anfitrión"))


func _on_conexion(estado: int, motivo: String) -> void:
	if motivo != "":
		estado_label.text = motivo
	if estado == Red.Conexion.CONECTADO:
		Sfx.tocar("checkpoint", -8.0)
		Ajustes.nombre_jugador = Red.mi_nombre
		Ajustes.guardar()
	_refrescar()


# ---------- acciones ----------

func _on_conectar() -> void:
	Sfx.tocar("click", -6.0)
	var direccion := campo_servidor.text.strip_edges()
	if direccion == "":
		estado_label.text = "Escribe la dirección del servidor (por ejemplo 203.0.113.10:%d)." % Red.PUERTO_POR_DEFECTO
		campo_servidor.grab_focus()
		return
	var host := direccion
	var puerto := Red.PUERTO_POR_DEFECTO
	var separador := direccion.rfind(":")
	if separador > 0 and direccion.substr(separador + 1).is_valid_int():
		host = direccion.left(separador)
		puerto = int(direccion.substr(separador + 1))
	Ajustes.direccion_servidor = direccion
	Ajustes.nombre_jugador = campo_nombre.text.strip_edges()
	Ajustes.guardar()
	var error := Red.conectar(host, puerto, _nombre(), campo_clave.text)
	if error != OK:
		estado_label.text = "No se pudo iniciar la conexión (error %d). Revisa la dirección." % error
	_refrescar()


func _on_crear() -> void:
	Sfx.tocar("click", -6.0)
	Ajustes.nombre_jugador = campo_nombre.text.strip_edges()
	Ajustes.guardar()
	var error := Red.crear_sala_local(_nombre(), campo_clave.text, casilla_red.button_pressed)
	if error != OK:
		estado_label.text = "No se pudo abrir la sala en el puerto %d (error %d). ¿Hay otra sala abierta?" % [Red.PUERTO_POR_DEFECTO, error]
	elif casilla_red.button_pressed:
		estado_label.text = "Sala abierta para tu red local. Tus amigos entran con la IP de esta computadora (%s)." % _ip_local()
	else:
		estado_label.text = "Sala abierta solo para esta computadora (para probar o jugar solo)."
	_refrescar()


func _on_nivel(paso: int) -> void:
	Sfx.tocar("click", -6.0)
	Red.elegir_nivel(wrapi(Red.nivel_indice + paso, 0, Partida.NIVELES.size()))


func _on_empezar() -> void:
	Sfx.tocar("click", -6.0)
	Red.empezar_carrera()


func _on_salir() -> void:
	Sfx.tocar("click", -6.0)
	Red.desconectar()
	estado_label.text = "Saliste de la sala."
	_refrescar()


func _on_volver() -> void:
	Sfx.tocar("click", -6.0)
	if Red.en_linea():
		Red.desconectar()
	cerrar.emit()


func _nombre() -> String:
	var nombre := Red.limpiar_nombre(campo_nombre.text)
	return nombre if nombre != "" else "Ahuacaty"


static func _ip_local() -> String:
	for ip in IP.get_local_addresses():
		if ip.begins_with("192.168.") or ip.begins_with("10.") or ip.begins_with("172."):
			return ip
	return "tu IP local"
