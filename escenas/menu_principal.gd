extends Node3D
# Menú principal: Ahuacaty posa sobre una plataforma mientras la cámara lo
# rodea despacio, y encima va la interfaz con los tres modos de juego. El modo
# Carrera abre la lista de los cinco niveles con sus récords.

const Controles := preload("res://escenas/controles.gd")
const Sfx := preload("res://escenas/sfx.gd")
const Registros := preload("res://escenas/registros.gd")
const Efectos := preload("res://escenas/efectos.gd")
const AJUSTES_SCENE := preload("res://escenas/ajustes_panel.tscn")
const LOBBY_SCENE := preload("res://escenas/lobby_panel.tscn")

@onready var camara: Camera3D = $Camara
@onready var ahuacaty: Node3D = $Escenario/Ahuacaty
@onready var modos_box: HBoxContainer = $UI/Raiz/Centro/Modos
@onready var panel_niveles: PanelContainer = $UI/Raiz/Centro/Niveles
@onready var niveles_grid: HBoxContainer = $UI/Raiz/Centro/Niveles/Margen/Columna/Grid
@onready var controles_label: Label = $UI/Raiz/Controles
@onready var boton_ajustes: Button = $UI/Raiz/BotonAjustes
@onready var centro: VBoxContainer = $UI/Raiz/Centro
@onready var ui: CanvasLayer = $UI

var angulo := 0.0
var tiempo := 0.0
var coleccionables: Array[Node3D] = []
var ajustes: Control # panel de ajustes abierto (o null)
var lobby: Control   # panel del multijugador abierto (o null)


func _ready() -> void:
	if Red.es_servidor:
		# Servidor dedicado («-- servidor»): Red cambia a servidor.tscn en el
		# siguiente frame; el menú no tiene nada que preparar.
		return
	Controles.registrar()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Sfx.musica("musica_menu", -11.0)
	var anim := ahuacaty.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if anim:
		anim.play("Idle")
	controles_label.text = Controles.descripcion()
	_crear_tarjetas_modos()
	_crear_tarjetas_niveles()
	panel_niveles.visible = false
	for n in $Escenario/Coleccionables.get_children():
		coleccionables.append(n)
	# Primer botón con foco para poder navegar con el teclado
	await get_tree().process_frame
	var primero := modos_box.find_child("Boton*", true, false) as Button
	if primero:
		primero.grab_focus()
	# Al volver de una carrera en línea se vuelve al lobby, no a las tarjetas
	if Red.abrir_lobby_al_volver:
		Red.abrir_lobby_al_volver = false
		_abrir_lobby()
		if lobby != null and Red.ultimo_motivo != "":
			lobby.estado_label.text = Red.ultimo_motivo
			Red.ultimo_motivo = ""


func _process(delta: float) -> void:
	tiempo += delta
	angulo += delta * 0.18
	var centro := ahuacaty.global_position + Vector3(0, 1.1, 0)
	camara.global_position = centro + Vector3(sin(angulo) * 7.5, 2.2 + sin(tiempo * 0.3) * 0.3, cos(angulo) * 7.5)
	camara.look_at(centro)
	for c in coleccionables:
		c.rotation.y += delta * 1.2
		c.position.y = 1.0 + sin(tiempo * 2.0 + c.position.x) * 0.15


# ---------- tarjetas ----------

func _crear_tarjetas_modos() -> void:
	for hijo in modos_box.get_children():
		hijo.queue_free()
	for m in Partida.MODOS:
		var tarjeta := _tarjeta(m.color, 320.0)
		var columna: VBoxContainer = tarjeta.get_node("Margen/Columna")
		_etiqueta(columna, m.nombre, 34, Color.WHITE, true)
		_etiqueta(columna, m.subtitulo, 20, m.color.lightened(0.35), true)
		var desc := _etiqueta(columna, m.descripcion, 18, Color(0.85, 0.87, 0.93))
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.custom_minimum_size = Vector2(276, 84)
		var separador := Control.new()
		separador.size_flags_vertical = Control.SIZE_EXPAND_FILL
		columna.add_child(separador)
		_etiqueta(columna, _texto_record(m.id), 17, Color(1.0, 0.85, 0.4))
		var boton := Button.new()
		boton.name = "Boton" + m.id.capitalize()
		boton.text = "Elegir nivel" if m.id == "carrera" else ("Entrar" if m.id == "en_linea" else "Jugar")
		boton.custom_minimum_size = Vector2(240, 60)
		boton.add_theme_font_size_override("font_size", 24)
		boton.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		boton.pressed.connect(_on_modo.bind(m.id))
		columna.add_child(boton)
		modos_box.add_child(tarjeta)


func _crear_tarjetas_niveles() -> void:
	for hijo in niveles_grid.get_children():
		hijo.queue_free()
	for i in Partida.NIVELES.size():
		var n: Dictionary = Partida.NIVELES[i]
		var tarjeta := _tarjeta(n.color, 236)
		var columna: VBoxContainer = tarjeta.get_node("Margen/Columna")
		_etiqueta(columna, "Nivel %d" % n.numero, 30, Color.WHITE, true)
		var nombre := _etiqueta(columna, n.nombre, 19, n.color.lightened(0.4), true)
		nombre.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		nombre.custom_minimum_size = Vector2(200, 56)
		var desc := _etiqueta(columna, n.descripcion, 15, Color(0.85, 0.87, 0.93))
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.custom_minimum_size = Vector2(200, 70)
		var separador := Control.new()
		separador.size_flags_vertical = Control.SIZE_EXPAND_FILL
		columna.add_child(separador)
		var record := _etiqueta(columna, _texto_record(n.id), 15, Color(1.0, 0.85, 0.4))
		record.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var boton := Button.new()
		boton.name = "BotonNivel%d" % n.numero
		boton.text = "Jugar"
		boton.custom_minimum_size = Vector2(160, 52)
		boton.add_theme_font_size_override("font_size", 22)
		boton.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		boton.pressed.connect(_on_nivel.bind(i))
		columna.add_child(boton)
		niveles_grid.add_child(tarjeta)


func _tarjeta(color: Color, ancho: float = 360.0) -> PanelContainer:
	var panel := PanelContainer.new()
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = Color(0.09, 0.1, 0.16, 0.9)
	estilo.border_color = color
	estilo.set_border_width_all(4)
	estilo.set_corner_radius_all(26)
	estilo.shadow_color = Color(0, 0, 0, 0.35)
	estilo.shadow_size = 10
	estilo.shadow_offset = Vector2(0, 6)
	panel.add_theme_stylebox_override("panel", estilo)
	panel.custom_minimum_size = Vector2(ancho, 0)
	var margen := MarginContainer.new()
	margen.name = "Margen"
	margen.add_theme_constant_override("margin_left", 22)
	margen.add_theme_constant_override("margin_right", 22)
	margen.add_theme_constant_override("margin_top", 20)
	margen.add_theme_constant_override("margin_bottom", 22)
	panel.add_child(margen)
	var columna := VBoxContainer.new()
	columna.name = "Columna"
	columna.add_theme_constant_override("separation", 8)
	margen.add_child(columna)
	return panel


func _etiqueta(padre: Node, texto: String, tamano: int, color: Color, negrita: bool = false) -> Label:
	var etiqueta := Label.new()
	etiqueta.text = texto
	etiqueta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	etiqueta.add_theme_font_size_override("font_size", tamano)
	etiqueta.add_theme_color_override("font_color", color)
	if negrita:
		etiqueta.add_theme_font_override("font", preload("res://fuentes/fredoka_bold.tres"))
	padre.add_child(etiqueta)
	return etiqueta


func _texto_record(id: String) -> String:
	if id == "en_linea":
		return "Con amigos, por Internet o en red local"
	if id == "carrera":
		var completados := 0
		for n in Partida.NIVELES:
			if not Registros.obtener(n.id).is_empty():
				completados += 1
		return "Niveles completados: %d / %d" % [completados, Partida.NIVELES.size()]
	var r := Registros.obtener(id)
	if r.is_empty():
		return "Récord: todavía no hay"
	match id:
		"galletas":
			return "Récord: %s sobrevivido · %d puntos" % [Registros.formatear_tiempo(r.tiempo), r.puntos]
		"fiebre":
			return "Récord: %d puntos" % r.puntos
		_:
			return "Récord: %d pts · %s" % [r.puntos, Registros.formatear_tiempo(r.tiempo)]


# ---------- botones ----------

func _on_modo(id: String) -> void:
	Sfx.tocar("click", -6.0)
	if id == "carrera":
		_mostrar_niveles(true)
	elif id == "en_linea":
		_abrir_lobby()
	else:
		Partida.jugar_modo(id)


func _on_nivel(indice: int) -> void:
	Sfx.tocar("click", -6.0)
	Partida.jugar_nivel(indice)


func _on_boton_volver_pressed() -> void:
	Sfx.tocar("click", -6.0)
	_mostrar_niveles(false)


# Multijugador: el lobby ocupa el centro en lugar de las tarjetas de modos
func _abrir_lobby() -> void:
	if lobby != null:
		return
	modos_box.visible = false
	panel_niveles.visible = false
	controles_label.visible = false
	lobby = LOBBY_SCENE.instantiate()
	lobby.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	centro.add_child(lobby)
	lobby.cerrar.connect(_cerrar_lobby)


func _cerrar_lobby() -> void:
	if lobby != null:
		lobby.queue_free()
		lobby = null
	modos_box.visible = true
	controles_label.visible = true
	await get_tree().process_frame
	var boton := modos_box.find_child("Boton" + "en_linea".capitalize(), true, false) as Button
	if boton:
		boton.grab_focus()


# Ajustes: el panel ocupa el centro en lugar de las tarjetas de modos
func _on_boton_ajustes_pressed() -> void:
	if ajustes != null:
		return
	Sfx.tocar("click", -6.0)
	modos_box.visible = false
	panel_niveles.visible = false
	controles_label.visible = false # el panel llega hasta abajo
	ajustes = AJUSTES_SCENE.instantiate()
	ajustes.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	centro.add_child(ajustes)
	ajustes.cerrar.connect(_cerrar_ajustes)


func _cerrar_ajustes() -> void:
	if ajustes != null:
		ajustes.queue_free()
		ajustes = null
	modos_box.visible = true
	controles_label.visible = true
	await get_tree().process_frame
	boton_ajustes.grab_focus()


func _on_boton_salir_pressed() -> void:
	Sfx.tocar("click", -6.0)
	get_tree().quit()


func _mostrar_niveles(ver: bool) -> void:
	panel_niveles.visible = ver
	modos_box.visible = not ver
	await get_tree().process_frame
	if ver:
		var primero := niveles_grid.find_child("BotonNivel1", true, false) as Button
		if primero:
			primero.grab_focus()
	else:
		var primero := modos_box.find_child("BotonCarrera", true, false) as Button
		if primero:
			primero.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pausa") and panel_niveles.visible and ajustes == null and lobby == null:
		_on_boton_volver_pressed()
