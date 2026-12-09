extends Node3D
# Base de los minijuegos (El piso de galletas, Fiebre de nachos): HUD, pausa,
# música, menú final con récord y vuelta al menú. Cada minijuego hereda de aquí
# y rellena _empezar(), _tic(delta) y _resumen().
#
# A diferencia del modo Carrera no hay checkpoints ni reintentos: la partida
# acaba cuando el minijuego llama a terminar().

const Controles := preload("res://escenas/controles.gd")
const Sfx := preload("res://escenas/sfx.gd")
const Transicion := preload("res://escenas/transicion.gd")
const Registros := preload("res://escenas/registros.gd")
const Efectos := preload("res://escenas/efectos.gd")
const HUD_SCENE := preload("res://escenas/hud.tscn")
const MENU_FINAL_SCENE := preload("res://escenas/menu_final.tscn")
const PAUSA_SCENE := preload("res://escenas/pausa.tscn")

@export var modo_id: String = "galletas"
@export var nombre_modo: String = "El piso de galletas"
@export var musica: String = "musica_galletas"
@export var limite_caida_y: float = -8.5
# En supervivencia el mejor tiempo es el MÁS LARGO (Registros guarda el más corto)
@export var tiempo_mas_largo_es_mejor: bool = false

var hud: CanvasLayer
var tiempo := 0.0
var score := 0
var terminado := false
var pausado := false
var empezado := false

@onready var player: CharacterBody3D = $Jugador


func _ready() -> void:
	Controles.registrar()
	hud = HUD_SCENE.instantiate()
	add_child(hud)
	hud.actualizar(0, 1, 0, 0, 0, 0)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Sfx.musica(musica)
	hud.mostrar_mensaje(nombre_modo, 1.4)
	_preparar()
	# Cuenta atrás de 3 segundos con el jugador congelado
	player.congelar()
	await get_tree().create_timer(1.2).timeout
	for n in [3, 2, 1]:
		hud.mostrar_mensaje(str(n), 0.6)
		Sfx.tocar("pitido", -6.0)
		await get_tree().create_timer(0.8).timeout
	hud.mostrar_mensaje("¡YA!", 0.8)
	Sfx.tocar("pitido_final", -4.0)
	player.controlable = true
	player.set_physics_process(true)
	empezado = true
	_empezar()


func _process(delta: float) -> void:
	if terminado or not empezado:
		return
	tiempo += delta
	_tic(delta)


func _physics_process(_delta: float) -> void:
	if not terminado and empezado and player.global_position.y < limite_caida_y:
		_caida()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pausa") and not terminado and not pausado:
		get_viewport().set_input_as_handled()
		_pausar()


# ---------- para sobrescribir ----------

func _preparar() -> void:
	pass


func _empezar() -> void:
	pass


func _tic(_delta: float) -> void:
	pass


# Qué pasa al caer a la baba (por defecto: fin de la partida)
func _caida() -> void:
	terminar("¡Has caído!")


# Filas del resumen: [nombre, valor, récord]
func _resumen(_record: Dictionary, _nuevos: Dictionary) -> Array:
	return []


# ---------- fin de la partida ----------

func terminar(titulo: String, victoria: bool = false) -> void:
	if terminado:
		return
	terminado = true
	var nuevos := _guardar_registro()
	var record := Registros.obtener(modo_id)
	if victoria:
		Sfx.tocar("victoria", -3.0)
		hud.mostrar_mensaje(titulo, 1.5)
		await player.celebrar(2.0)
	else:
		await player.morir()
	hud.mostrar_pantalla(titulo, "")
	await get_tree().create_timer(1.0).timeout
	hud.pantalla.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Sfx.volumen_musica(-20.0, 1.0)
	var menu := MENU_FINAL_SCENE.instantiate()
	add_child(menu)
	menu.volver_al_inicio.connect(Partida.ir_al_menu)
	var subtitulo := "¡Nuevo récord!" if (nuevos.get("puntos", false) or nuevos.get("tiempo", false)) else nombre_modo
	menu.mostrar_resumen("¡Fin de la partida!", subtitulo, _resumen(record, nuevos))


# Guarda puntos y tiempo. Devuelve {puntos: bool, tiempo: bool} con lo que se batió.
func _guardar_registro() -> Dictionary:
	if not tiempo_mas_largo_es_mejor:
		return Registros.guardar(modo_id, score, tiempo)
	var anterior := Registros.obtener(modo_id)
	var config := ConfigFile.new()
	config.load(Registros.RUTA)
	var mejor_puntos: bool = anterior.is_empty() or score > int(anterior.puntos)
	var mejor_tiempo: bool = anterior.is_empty() or tiempo > float(anterior.tiempo)
	if mejor_puntos:
		config.set_value(modo_id, "puntos", score)
	if mejor_tiempo:
		config.set_value(modo_id, "tiempo", tiempo)
	config.set_value(modo_id, "partidas", int(anterior.get("partidas", 0)) + 1)
	config.save(Registros.RUTA)
	return {"puntos": mejor_puntos, "tiempo": mejor_tiempo}


# ---------- pausa ----------

func _pausar() -> void:
	pausado = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Sfx.tocar("pausa", -6.0)
	Sfx.volumen_musica(-24.0)
	var menu := PAUSA_SCENE.instantiate()
	add_child(menu)
	menu.continuar.connect(_reanudar.bind(menu))
	menu.reiniciar.connect(func() -> void:
		_reanudar(menu)
		Transicion.cambiar(get_tree().reload_current_scene))
	menu.volver_al_inicio.connect(func() -> void:
		_reanudar(menu)
		Partida.ir_al_menu())
	menu.salir.connect(func() -> void: get_tree().quit())


func _reanudar(menu: Node) -> void:
	get_tree().paused = false
	pausado = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Sfx.volumen_musica(-12.0)
	menu.queue_free()


# Los coleccionables y villanos llaman a estos métodos del nivel actual
func recoger_coleccionable(coleccionable: Node) -> void:
	score += coleccionable.valor
	_actualizar_hud()


func add_score(cantidad: int) -> void:
	score += cantidad
	_actualizar_hud()


func enemigo_eliminado(_villano: Node) -> void:
	pass


func perder(titulo: String) -> void:
	terminar(titulo)


func _actualizar_hud() -> void:
	pass
