extends Node3D
# Orquesta el nivel: HUD, puntos y rangos (level up), meta, checkpoints,
# perder (caer a la baba, villanos, pinchos), pantalla de título, pausa, menú
# final, récords y transiciones. Es la versión 3D del main.gd de
# «Esquiva y recoge»: misma estructura, mismas reglas.
#
# Lo usa escenas/nivel1.tscn (generado por herramientas/nivel1.py). Para otro
# nivel basta con otra escena con este script y sus propios valores en el
# Inspector (nivel_id, nombre_nivel, siguiente_nivel, limite_caida_y).

const Controles := preload("res://escenas/controles.gd")
const Sfx := preload("res://escenas/sfx.gd")
const Transicion := preload("res://escenas/transicion.gd")
const Registros := preload("res://escenas/registros.gd")
const Coleccionable := preload("res://escenas/coleccionable.gd")
const HUD_SCENE := preload("res://escenas/hud.tscn")
const MENU_FINAL_SCENE := preload("res://escenas/menu_final.tscn")
const PAUSA_SCENE := preload("res://escenas/pausa.tscn")

# Identidad del nivel
@export var nivel_id: String = "nivel1"       # clave con la que se guardan los récords
@export var nombre_nivel: String = "Nivel 1"  # se muestra en el título y al empezar
# Escena que carga el botón "Siguiente nivel" del menú final. Si está vacía se
# busca el siguiente en el catálogo de Partida; si tampoco hay, el botón sale
# deshabilitado como "Siguiente nivel (incoming)".
@export var siguiente_nivel: PackedScene
# Pista de música del nivel (sonidos/<musica>.ogg)
@export var musica: String = "musica_nivel1"
# Level up: cada tantos puntos el jugador sube de rango. Rango 2 da doble
# salto, rango 3 un dash casi sin espera, y todos un poco de velocidad.
@export var puntos_por_rango: int = 100
@export var velocidad_extra_por_rango: float = 0.10 # 0.10 = 10% más rápido por rango
const RECOMPENSAS := {2: "Doble salto", 3: "Dash rápido"}
# Perder: por debajo de esta altura se considera que cayó a la baba
@export var limite_caida_y: float = -8.5
@export var espera_tras_perder: float = 1.6

# ---- Estado que sobrevive a los reinicios del nivel ----
# Al ser static vive en el script, no en la escena, así que reload_current_scene()
# no lo borra. Se limpia al volver al inicio o al pasar de nivel.
static var partida_iniciada: bool = false
static var muertes: int = 0
static var tiempo_intentos_previos: float = 0.0
# {ruta, posicion, yaw, puntos, rango, recogidos, eliminados} o vacío si no hay
static var checkpoint: Dictionary = {}

# ---- Estado del intento actual ----
var score: int = 0
var rango: int = 1
var puntos_maximos: int = 0
var nachos_total: int = 0
var coronas_total: int = 0
var nachos: int = 0
var coronas: int = 0
var recogidos: Array[String] = []  # rutas de los coleccionables ya tomados
var eliminados: Array[String] = [] # rutas de los villanos aplastados
var tiempo_intento: float = 0.0    # segundos jugados en este intento
var terminado := false # true al perder o al completar: se para el reloj y ya no se revisa nada más
var en_titulo := false # (compatibilidad) el título ahora es el menú principal
var pausado := false
var hud: CanvasLayer
var velocidad_base: float
var dash_cooldown_base: float
# Carrera en línea (red.gd): se espera la salida sincronizada, se manda la
# posición a los demás y al llegar se esperan los resultados del servidor.
var en_linea := false
var esperando_salida := false
var completado := false
var _resultados: Array = []
var _celebracion_lista := false

@onready var player: CharacterBody3D = $Jugador


func _ready() -> void:
	Controles.registrar()
	velocidad_base = player.speed
	dash_cooldown_base = player.dash_cooldown
	hud = HUD_SCENE.instantiate()
	add_child(hud)
	_contar_coleccionables()
	_conectar_metas()
	_restaurar_checkpoint()
	_actualizar_hud()
	if not partida_iniciada:
		# Escena ejecutada directamente desde el editor (F6): se juega sin pasar por el menú
		partida_iniciada = true
		muertes = 0
		tiempo_intentos_previos = 0.0
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Sfx.musica(musica)
	en_linea = Red.en_carrera()
	if en_linea:
		_preparar_en_linea()
	elif checkpoint.is_empty():
		hud.mostrar_mensaje(nombre_nivel, 1.2)
	else:
		hud.mostrar_aviso("Desde el checkpoint", 1.2)


func _process(delta: float) -> void:
	if not terminado and not en_titulo and not esperando_salida:
		tiempo_intento += delta
		hud.actualizar_tiempo(tiempo_intentos_previos + tiempo_intento)


func _physics_process(_delta: float) -> void:
	if not terminado and not en_titulo and not esperando_salida and player.global_position.y < limite_caida_y:
		perder("¡Has caído!")
	if en_linea:
		var bits := 0
		if player.caminando():
			bits |= Red.CAMINANDO
		if terminado and not completado:
			bits |= Red.MUERTO
		if completado:
			bits |= Red.CELEBRANDO
		Red.enviar_estado(player.global_position, player.modelo.rotation.y, bits)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pausa") and not terminado and not en_titulo and not pausado:
		get_viewport().set_input_as_handled()
		_pausar()


# ---------- Puntos y rangos ----------

func add_score(amount: int) -> void:
	score += amount
	while score >= rango * puntos_por_rango:
		_subir_rango()
	_actualizar_hud()


func recoger_coleccionable(coleccionable: Node) -> void:
	recogidos.append(_ruta(coleccionable))
	if coleccionable.tipo == Coleccionable.Tipo.CORONA:
		coronas += 1
	else:
		nachos += 1
	add_score(coleccionable.valor)


func enemigo_eliminado(villano: Node) -> void:
	eliminados.append(_ruta(villano))


func _subir_rango() -> void:
	rango += 1
	_aplicar_rango()
	var recompensa: String = RECOMPENSAS.get(rango, "+%d%% velocidad" % int(velocidad_extra_por_rango * 100))
	hud.mostrar_mensaje("¡LEVEL UP!\nRango %d: %s" % [rango, recompensa], 1.6)
	Sfx.tocar("level_up", -4.0)
	player.sacudir_camara(0.12, 0.3)


# Aplica al jugador las mejoras del rango actual (también al reaparecer)
func _aplicar_rango() -> void:
	player.speed = velocidad_base * pow(1.0 + velocidad_extra_por_rango, rango - 1)
	player.saltos_extra = 1 if rango >= 2 else 0
	player.dash_cooldown = dash_cooldown_base * (0.35 if rango >= 3 else 1.0)


func _actualizar_hud() -> void:
	hud.actualizar(score, rango, nachos, nachos_total, coronas, coronas_total)


# Cuenta los coleccionables del nivel (están en el grupo "coleccionables")
func _contar_coleccionables() -> void:
	puntos_maximos = 0
	nachos_total = 0
	coronas_total = 0
	for c in get_tree().get_nodes_in_group("coleccionables"):
		puntos_maximos += c.valor
		if c.tipo == Coleccionable.Tipo.CORONA:
			coronas_total += 1
		else:
			nachos_total += 1


# Ruta relativa al nivel: sirve para reconocer el nodo tras recargar la escena
func _ruta(nodo: Node) -> String:
	return String(get_path_to(nodo))


# ---------- Checkpoints ----------

func activar_checkpoint(punto: Node3D) -> void:
	checkpoint = {
		"ruta": _ruta(punto),
		"posicion": punto.global_position,
		"yaw": player.pivote.rotation_degrees.y,
		"puntos": score,
		"rango": rango,
		"nachos": nachos,
		"coronas": coronas,
		"recogidos": recogidos.duplicate(),
		"eliminados": eliminados.duplicate(),
	}
	hud.mostrar_aviso("Checkpoint")


# Al reaparecer: coloca al jugador en el checkpoint y devuelve puntos, rango,
# coleccionables ya recogidos y villanos ya eliminados.
func _restaurar_checkpoint() -> void:
	if checkpoint.is_empty():
		return
	score = checkpoint.puntos
	rango = checkpoint.rango
	nachos = checkpoint.nachos
	coronas = checkpoint.coronas
	_aplicar_rango()
	recogidos.assign(checkpoint.recogidos)
	eliminados.assign(checkpoint.eliminados)
	for ruta in recogidos + eliminados:
		var nodo := get_node_or_null(NodePath(ruta))
		if nodo:
			nodo.queue_free()
	var punto := get_node_or_null(NodePath(checkpoint.ruta))
	if punto and punto.has_method("activar"):
		punto.activar(false)
	player.global_position = checkpoint.posicion + Vector3(0, 0.3, 0)
	player.velocity = Vector3.ZERO
	player.fijar_yaw_camara(checkpoint.yaw)


# ---------- Perder ----------

# Lo llaman la caída (aquí), los villanos (villano.gd) y los pinchos (pinchos.gd)
func perder(titulo: String) -> void:
	if terminado or en_titulo:
		return
	terminado = true
	muertes += 1
	tiempo_intentos_previos += tiempo_intento
	var subtitulo := "Volviendo al inicio..." if checkpoint.is_empty() else "Volviendo al checkpoint..."
	await player.morir()
	hud.mostrar_pantalla(titulo, subtitulo)
	await get_tree().create_timer(espera_tras_perder).timeout
	Transicion.cambiar(get_tree().reload_current_scene)


# ---------- Meta ----------

func _conectar_metas() -> void:
	for meta in find_children("*", "Area3D", true, false):
		if meta.has_signal("nivel_completado"):
			meta.nivel_completado.connect(_on_nivel_completado)
			meta.animacion_terminada.connect(_mostrar_menu_final)


func _on_nivel_completado() -> void:
	terminado = true # se para el reloj; ya no cuentan caídas ni villanos
	completado = true
	Sfx.tocar("victoria", -3.0)
	hud.mostrar_mensaje("¡META!", 1.5)
	if en_linea:
		Red.llegue(tiempo_intentos_previos + tiempo_intento, score, muertes)


func _mostrar_menu_final() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Sfx.volumen_musica(-20.0, 1.0)
	var tiempo_total := tiempo_intentos_previos + tiempo_intento
	var nuevos := Registros.guardar(nivel_id, score, tiempo_total)
	var record := Registros.obtener(nivel_id)
	if en_linea:
		# En línea no hay «Siguiente nivel»: se esperan los resultados de la carrera
		_celebracion_lista = true
		if _resultados.is_empty():
			hud.mostrar_mensaje("Esperando a los demás…")
		else:
			_mostrar_resultados()
		return
	var menu := MENU_FINAL_SCENE.instantiate()
	add_child(menu)
	menu.volver_al_inicio.connect(_volver_al_inicio)
	menu.ir_al_siguiente_nivel.connect(_ir_al_siguiente_nivel)
	menu.mostrar(score, puntos_maximos, tiempo_total, muertes, _hay_siguiente(), record, nuevos)


# ---------- Pausa ----------

func _pausar() -> void:
	pausado = true
	# En línea el juego no se detiene: los demás siguen corriendo
	get_tree().paused = not en_linea
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Sfx.tocar("pausa", -6.0)
	Sfx.volumen_musica(-24.0)
	var menu := PAUSA_SCENE.instantiate()
	add_child(menu)
	if en_linea:
		menu.modo_en_linea()
	menu.continuar.connect(_reanudar.bind(menu))
	menu.reiniciar.connect(func() -> void:
		_reanudar(menu)
		_reiniciar_nivel())
	menu.volver_al_inicio.connect(func() -> void:
		_reanudar(menu)
		if en_linea:
			Red.abandonar_carrera()
		else:
			_volver_al_inicio())
	menu.salir.connect(_salir)


func _reanudar(menu: Node) -> void:
	get_tree().paused = false
	pausado = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Sfx.volumen_musica(-12.0)
	menu.queue_free()


# ---------- Carrera en línea ----------

func _preparar_en_linea() -> void:
	player.pintar(Red.mi_color())
	Red.resultados_recibidos.connect(_on_resultados)
	Red.puesto_recibido.connect(_on_puesto)
	Red.nivel_listo(self)
	if Red.salida_dada:
		hud.mostrar_aviso("Desde el checkpoint", 1.2)
		return
	# Todos cargan el nivel y el servidor da la salida a la vez
	esperando_salida = true
	player.congelar()
	hud.mostrar_mensaje("Esperando a los demás…")
	Red.salida.connect(_cuenta_atras, CONNECT_ONE_SHOT)


func _cuenta_atras(segundos: float) -> void:
	for i in range(int(roundf(segundos)), 0, -1):
		if not is_inside_tree() or terminado:
			return
		hud.mostrar_mensaje(str(i), 0.85)
		Sfx.tocar("tic", -4.0)
		await get_tree().create_timer(1.0).timeout
	if not is_inside_tree() or terminado:
		return
	hud.mostrar_mensaje("¡Ya!", 0.8)
	Sfx.tocar("pitido_final", -4.0)
	esperando_salida = false
	player.descongelar()


func _on_puesto(puesto: int) -> void:
	await get_tree().create_timer(1.3).timeout # después del «¡META!»
	if is_inside_tree() and not has_node("MenuFinal"):
		hud.mostrar_mensaje("¡Llegaste primero!" if puesto == 1 else "¡Llegaste en %d.º lugar!" % puesto, 2.0)


# Resultados del servidor. Si este jugador no había llegado (se agotó el tiempo
# extra) la carrera se le acaba aquí mismo.
func _on_resultados(lista: Array) -> void:
	_resultados = lista
	if completado:
		if _celebracion_lista:
			_mostrar_resultados()
		return # se mostrarán al acabar la celebración
	terminado = true
	esperando_salida = false
	player.congelar()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Sfx.volumen_musica(-20.0, 1.0)
	_mostrar_resultados()


func _mostrar_resultados() -> void:
	if has_node("MenuFinal"):
		return
	var filas: Array = []
	var titulo := "¡Fin de la carrera!"
	for r in _resultados:
		var nombre: String = str(r.nombre) + ("  (tú)" if int(r.id) == Red.mi_id else "")
		if r.llego:
			filas.append(["%d.º  %s" % [int(r.puesto), nombre], Red.formatear_tiempo(float(r.tiempo)), "%d pts" % int(r.puntos)])
			if int(r.id) == Red.mi_id and int(r.puesto) == 1:
				titulo = "¡Ganaste!"
		else:
			filas.append(["—  " + nombre, "no llegó", "%d pts" % int(r.puntos)])
	var menu := MENU_FINAL_SCENE.instantiate()
	menu.name = "MenuFinal"
	add_child(menu)
	menu.volver_al_inicio.connect(Red.volver_al_lobby)
	menu.mostrar_resumen(titulo, nombre_nivel, filas, "Volver al lobby", ["", "Tiempo", "Puntos"])


# ---------- Cambios de escena ----------

# "Volver al inicio": al menú principal
func _volver_al_inicio() -> void:
	Partida.ir_al_menu()


# Desde la pausa: el nivel otra vez desde el principio
func _reiniciar_nivel() -> void:
	_reiniciar_estadisticas()
	Transicion.cambiar(get_tree().reload_current_scene)


func _indice_en_catalogo() -> int:
	for i in Partida.NIVELES.size():
		if Partida.NIVELES[i].id == nivel_id:
			return i
	return -1


func _hay_siguiente() -> bool:
	if siguiente_nivel != null:
		return true
	var i := _indice_en_catalogo()
	return i >= 0 and i + 1 < Partida.NIVELES.size()


func _ir_al_siguiente_nivel() -> void:
	_reiniciar_estadisticas()
	if siguiente_nivel != null:
		var escena := siguiente_nivel
		Transicion.cambiar(func() -> void: get_tree().change_scene_to_packed(escena))
	else:
		Partida.jugar_nivel(_indice_en_catalogo() + 1)


func _reiniciar_estadisticas() -> void:
	muertes = 0
	tiempo_intentos_previos = 0.0
	checkpoint = {}


func _salir() -> void:
	get_tree().quit()
