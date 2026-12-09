extends PanelContainer
# Panel de ajustes (escenas/ajustes_panel.tscn). Lo abren el menú principal y
# la pausa; cambia los valores del autoload Ajustes, los aplica al momento y los
# guarda en disco. Emite `cerrar` con el botón Volver o con Esc.
#
#   var panel := AJUSTES_SCENE.instantiate()
#   add_child(panel)
#   panel.cerrar.connect(...)
#
# Filas: música y efectos (deslizadores), sensibilidad de la cámara
# (deslizador), invertir cámara, pantalla completa y calidad gráfica (botones
# que alternan), y abajo «Borrar récords» (pide confirmación) y «Volver».
const Sfx := preload("res://escenas/sfx.gd")
const Registros := preload("res://escenas/registros.gd")
const FUENTE_NEGRITA := preload("res://fuentes/fredoka_bold.tres")

const COLOR_TITULO := Color(0.7, 0.82, 1.0)
const COLOR_TEXTO := Color(1, 1, 1)
const COLOR_VALOR := Color(1.0, 0.9, 0.3)
const COLOR_ACENTO := Color(1.0, 0.45, 0.7)

signal cerrar

var deslizador_musica: HSlider
var deslizador_efectos: HSlider
var deslizador_sensibilidad: HSlider
var boton_invertir: Button
var boton_pantalla: Button
var boton_calidad: Button
var boton_borrar: Button
var boton_volver: Button
var _confirmar_borrado := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS # también en pausa
	_estilo_panel()
	_construir()
	_refrescar()
	await get_tree().process_frame
	deslizador_musica.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pausa") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_on_volver()


# ---------- construcción ----------

func _estilo_panel() -> void:
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = Color(0.09, 0.1, 0.16, 0.94)
	estilo.border_color = Color(0.6, 0.75, 1.0)
	estilo.set_border_width_all(5)
	estilo.set_corner_radius_all(32)
	estilo.shadow_color = Color(0, 0, 0, 0.35)
	estilo.shadow_size = 12
	estilo.shadow_offset = Vector2(0, 6)
	add_theme_stylebox_override("panel", estilo)


func _construir() -> void:
	var margen := MarginContainer.new()
	margen.name = "Margen"
	for lado in ["left", "right"]:
		margen.add_theme_constant_override("margin_" + lado, 56)
	margen.add_theme_constant_override("margin_top", 34)
	margen.add_theme_constant_override("margin_bottom", 40)
	add_child(margen)
	var columna := VBoxContainer.new()
	columna.name = "Columna"
	columna.add_theme_constant_override("separation", 18)
	margen.add_child(columna)

	var titulo := Label.new()
	titulo.text = "Ajustes"
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	titulo.add_theme_font_override("font", FUENTE_NEGRITA)
	titulo.add_theme_font_size_override("font_size", 72)
	titulo.add_theme_color_override("font_color", COLOR_TITULO)
	titulo.add_theme_color_override("font_outline_color", Color.BLACK)
	titulo.add_theme_constant_override("outline_size", 14)
	columna.add_child(titulo)

	var filas := GridContainer.new()
	filas.name = "Filas"
	filas.columns = 3
	filas.add_theme_constant_override("h_separation", 26)
	filas.add_theme_constant_override("v_separation", 14)
	columna.add_child(filas)

	deslizador_musica = _fila_deslizador(filas, "Música", 0, 100, 5, _on_musica)
	deslizador_efectos = _fila_deslizador(filas, "Efectos de sonido", 0, 100, 5, _on_efectos)
	deslizador_sensibilidad = _fila_deslizador(filas, "Sensibilidad de la cámara",
		int(Ajustes.SENSIBILIDAD_MINIMA * 100), int(Ajustes.SENSIBILIDAD_MAXIMA * 100), 10, _on_sensibilidad)
	boton_invertir = _fila_boton(filas, "Invertir cámara vertical", _on_invertir)
	boton_pantalla = _fila_boton(filas, "Pantalla completa", _on_pantalla)
	boton_calidad = _fila_boton(filas, "Calidad gráfica", _on_calidad)

	var nota := Label.new()
	nota.text = "Los cambios se aplican y se guardan al momento."
	nota.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nota.add_theme_font_size_override("font_size", 18)
	nota.add_theme_color_override("font_color", Color(1, 1, 1, 0.65))
	columna.add_child(nota)

	var botones := HBoxContainer.new()
	botones.name = "Botones"
	botones.alignment = BoxContainer.ALIGNMENT_CENTER
	botones.add_theme_constant_override("separation", 24)
	columna.add_child(botones)
	boton_borrar = _boton(botones, "BotonBorrar", "Borrar récords", _on_borrar)
	boton_volver = _boton(botones, "BotonVolver", "Volver", _on_volver)


func _fila_deslizador(filas: GridContainer, nombre: String, minimo: int, maximo: int, paso: int, al_cambiar: Callable) -> HSlider:
	_etiqueta(filas, nombre)
	var deslizador := HSlider.new()
	deslizador.name = "Deslizador" + nombre.get_slice(" ", 0)
	deslizador.min_value = minimo
	deslizador.max_value = maximo
	deslizador.step = paso
	deslizador.custom_minimum_size = Vector2(420, 44)
	deslizador.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	deslizador.focus_mode = Control.FOCUS_ALL
	_estilo_deslizador(deslizador)
	deslizador.value_changed.connect(al_cambiar)
	deslizador.drag_ended.connect(func(cambio: bool) -> void:
		if cambio:
			Sfx.tocar("nacho", -8.0))
	filas.add_child(deslizador)
	var valor := Label.new()
	valor.name = "Valor" + nombre.get_slice(" ", 0)
	valor.custom_minimum_size = Vector2(90, 0)
	valor.add_theme_font_override("font", FUENTE_NEGRITA)
	valor.add_theme_font_size_override("font_size", 26)
	valor.add_theme_color_override("font_color", COLOR_VALOR)
	filas.add_child(valor)
	deslizador.set_meta("etiqueta_valor", valor)
	return deslizador


func _fila_boton(filas: GridContainer, nombre: String, al_pulsar: Callable) -> Button:
	_etiqueta(filas, nombre)
	var boton := Button.new()
	boton.name = "Boton" + nombre.get_slice(" ", 0)
	boton.custom_minimum_size = Vector2(420, 52)
	boton.add_theme_font_size_override("font_size", 24)
	boton.pressed.connect(al_pulsar)
	filas.add_child(boton)
	var relleno := Control.new()
	relleno.custom_minimum_size = Vector2(90, 0)
	filas.add_child(relleno)
	return boton


func _etiqueta(padre: Node, texto: String) -> void:
	var etiqueta := Label.new()
	etiqueta.text = texto
	etiqueta.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	etiqueta.custom_minimum_size = Vector2(330, 0)
	etiqueta.add_theme_font_size_override("font_size", 26)
	etiqueta.add_theme_color_override("font_color", COLOR_TEXTO)
	padre.add_child(etiqueta)


func _boton(padre: Node, nombre: String, texto: String, al_pulsar: Callable) -> Button:
	var boton := Button.new()
	boton.name = nombre
	boton.text = texto
	boton.custom_minimum_size = Vector2(260, 64)
	boton.add_theme_font_size_override("font_size", 28)
	boton.pressed.connect(al_pulsar)
	padre.add_child(boton)
	return boton


# Deslizador a juego con los botones del tema: carril oscuro, relleno rosa y
# un círculo claro como agarre (el círculo es un GradientTexture2D radial).
func _estilo_deslizador(deslizador: HSlider) -> void:
	var carril := StyleBoxFlat.new()
	carril.bg_color = Color(0.2, 0.22, 0.32)
	carril.set_corner_radius_all(8)
	carril.content_margin_top = 7
	carril.content_margin_bottom = 7
	var relleno := StyleBoxFlat.new()
	relleno.bg_color = COLOR_ACENTO
	relleno.set_corner_radius_all(8)
	relleno.content_margin_top = 7
	relleno.content_margin_bottom = 7
	deslizador.add_theme_stylebox_override("slider", carril)
	deslizador.add_theme_stylebox_override("grabber_area", relleno)
	deslizador.add_theme_stylebox_override("grabber_area_highlight", relleno)
	deslizador.add_theme_icon_override("grabber", _circulo(Color(1, 1, 1)))
	deslizador.add_theme_icon_override("grabber_highlight", _circulo(COLOR_VALOR))
	deslizador.add_theme_icon_override("grabber_disabled", _circulo(Color(0.6, 0.6, 0.65)))


static func _circulo(color: Color) -> Texture2D:
	var gradiente := Gradient.new()
	gradiente.set_color(0, color)
	gradiente.set_color(1, Color(color, 0.0))
	gradiente.add_point(0.86, color)
	gradiente.add_point(0.9, Color(color, 0.0))
	var textura := GradientTexture2D.new()
	textura.gradient = gradiente
	textura.fill = GradientTexture2D.FILL_RADIAL
	textura.fill_from = Vector2(0.5, 0.5)
	textura.fill_to = Vector2(1.0, 0.5)
	textura.width = 32
	textura.height = 32
	return textura


# ---------- valores ----------

func _refrescar() -> void:
	deslizador_musica.set_value_no_signal(roundf(Ajustes.volumen_musica * 100.0))
	deslizador_efectos.set_value_no_signal(roundf(Ajustes.volumen_efectos * 100.0))
	deslizador_sensibilidad.set_value_no_signal(roundf(Ajustes.sensibilidad * 100.0))
	for d in [deslizador_musica, deslizador_efectos, deslizador_sensibilidad]:
		_mostrar_valor(d)
	boton_invertir.text = "Sí" if Ajustes.invertir_camara else "No"
	boton_pantalla.text = "Sí" if Ajustes.pantalla_completa else "No, en ventana"
	boton_calidad.text = Ajustes.descripcion_calidad()
	if not _confirmar_borrado:
		boton_borrar.text = "Borrar récords"


func _mostrar_valor(deslizador: HSlider) -> void:
	var etiqueta := deslizador.get_meta("etiqueta_valor") as Label
	etiqueta.text = "%d %%" % int(deslizador.value)


func _aplicar_y_guardar() -> void:
	Ajustes.aplicar()
	Ajustes.guardar()
	_refrescar()


func _on_musica(valor: float) -> void:
	Ajustes.volumen_musica = valor / 100.0
	_aplicar_y_guardar()


func _on_efectos(valor: float) -> void:
	Ajustes.volumen_efectos = valor / 100.0
	_aplicar_y_guardar()


func _on_sensibilidad(valor: float) -> void:
	Ajustes.sensibilidad = valor / 100.0
	_aplicar_y_guardar()


func _on_invertir() -> void:
	Sfx.tocar("click", -6.0)
	Ajustes.invertir_camara = not Ajustes.invertir_camara
	_aplicar_y_guardar()


func _on_pantalla() -> void:
	Sfx.tocar("click", -6.0)
	Ajustes.pantalla_completa = not Ajustes.pantalla_completa
	_aplicar_y_guardar()


func _on_calidad() -> void:
	Sfx.tocar("click", -6.0)
	Ajustes.calidad = (Ajustes.calidad + 1) % Ajustes.CALIDADES.size()
	_aplicar_y_guardar()


func _on_borrar() -> void:
	Sfx.tocar("click", -6.0)
	if not _confirmar_borrado:
		_confirmar_borrado = true
		boton_borrar.text = "¿Seguro? Pulsa otra vez"
		return
	Registros.borrar()
	_confirmar_borrado = false
	boton_borrar.text = "Récords borrados"
	boton_borrar.disabled = true


func _on_volver() -> void:
	Sfx.tocar("click", -6.0)
	cerrar.emit()
