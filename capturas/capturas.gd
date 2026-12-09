extends Node
# Genera las imágenes del informe (docs/img/*.png) y de paso comprueba las
# mecánicas principales del menú, los cinco niveles y los dos minijuegos.
# Se ejecuta desde la terminal (las imágenes salen siempre a 1600 px de ancho,
# aunque el juego vaya a pantalla completa):
#
#   godot --path . res://capturas/capturas.tscn
#   godot --path . res://capturas/capturas.tscn -- solo=nivel3,fichas
#
# El nodo se cuelga de la raíz del árbol (no de la escena), así sobrevive al
# cambio de escena y puede manejar el nivel desde fuera: teletransporta al
# jugador, dispara menús, activa checkpoints, etc.

const RUTA_NIVEL1 := "res://escenas/nivel1.tscn"
const RUTA_NIVEL2 := "res://escenas/nivel2.tscn"
const RUTA_MENU := "res://escenas/menu_principal.tscn"
const CARPETA := "res://docs/img/"
const ANCHO_CAPTURA := 1600
const TAMANO_ICONO := 1024
const NivelScript := preload("res://escenas/nivel.gd")
const MENU_FINAL_SCENE := preload("res://escenas/menu_final.tscn")

var fallos: Array[String] = []
var pruebas := 0


func _ready() -> void:
	await get_tree().process_frame
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(CARPETA))
	# «-- solo=nivel3,fichas» ejecuta solo esas secciones; «-- solo-fichas» equivale a «solo=fichas»
	var secciones := {"menu": _menu, "nivel1": _nivel1, "nivel2": _nivel2, "nivel3": _nivel3, "nivel4": _nivel4,
		"nivel5": _nivel5, "galletas": _galletas, "fiebre": _fiebre, "en_linea": _en_linea, "fichas": _capturar_elementos}
	var elegidas: PackedStringArray = secciones.keys()
	for arg in OS.get_cmdline_user_args():
		if arg == "solo-fichas":
			elegidas = ["fichas"]
		elif arg.begins_with("solo="):
			elegidas = arg.trim_prefix("solo=").split(",", false)
	for id in secciones:
		if id in elegidas:
			await secciones[id].call()
	print("\n=== PRUEBAS: %d, fallos: %d ===" % [pruebas, fallos.size()])
	for f in fallos:
		print("  FALLO: ", f)
	get_tree().quit(1 if fallos.size() > 0 else 0)


# =====================================================================
#  Nivel 1
# =====================================================================

func _nivel1() -> void:
	# ---------- 1. Carga del nivel ----------
	NivelScript.checkpoint = {}
	NivelScript.muertes = 0
	NivelScript.tiempo_intentos_previos = 0.0
	NivelScript.partida_iniciada = true
	get_tree().change_scene_to_file(RUTA_NIVEL1)
	await _esperar(0.9)
	var nivel := get_tree().current_scene
	_comprobar(nivel != null and nivel.has_method("perder"), "el nivel carga con su script")
	_comprobar(nivel._hay_siguiente(), "el nivel 1 enlaza con el nivel 2 (catálogo)")
	var jugador: CharacterBody3D = nivel.get_node("Jugador")

	# ---------- 2. Jugando: corre por la salida ----------
	Input.action_press("mover_adelante")
	await _esperar(1.1)
	_comprobar(jugador.global_position.x > 6.0, "el jugador avanza al pulsar adelante (x=%.1f)" % jugador.global_position.x)
	var anim := jugador.anim as AnimationPlayer
	_comprobar(anim != null and anim.current_animation == "WALK", "animación WALK al correr")
	await _capturar("jugando_salida")
	Input.action_release("mover_adelante")
	await _esperar(0.5)
	_comprobar(anim.current_animation == "Idle", "animación Idle al parar")

	# ---------- 3. Recoger un nacho y una corona ----------
	var puntos_antes: int = nivel.score
	var nacho := nivel.get_node("Coleccionables/Nacho1") as Area3D
	await _teletransportar(jugador, nacho.global_position + Vector3(0, 0.1, 0), -90)
	await _esperar(0.4)
	_comprobar(nivel.score == puntos_antes + 10, "un nacho suma 10 (score=%d)" % nivel.score)
	_comprobar(nivel.nachos == 1, "el HUD cuenta 1 nacho")
	var corona := nivel.get_node("Coleccionables/Corona1") as Area3D
	await _teletransportar(jugador, corona.global_position + Vector3(0, 0.1, 0), -90)
	await _esperar(0.3)
	_comprobar(nivel.score == puntos_antes + 60, "una corona suma 50 (score=%d)" % nivel.score)
	# Más nachos para llegar al rango 2 (doble salto)
	for i in range(2, 7):
		var n := nivel.get_node_or_null("Coleccionables/Nacho%d" % i) as Area3D
		if n:
			await _teletransportar(jugador, n.global_position + Vector3(0, 0.1, 0), -90)
			await _esperar(0.15)
	_comprobar(nivel.rango == 2, "con 110 puntos se sube al rango 2 (rango=%d, score=%d)" % [nivel.rango, nivel.score])
	_comprobar(jugador.saltos_extra == 1, "el rango 2 da doble salto")
	await _esperar(0.2)
	nivel.hud.mostrar_mensaje("¡LEVEL UP!\nRango 2: Doble salto", 0.0)
	await _teletransportar(jugador, Vector3(42, 2.5, 0), -90, -20)
	await _esperar(0.3)
	await _capturar("level_up")
	nivel.hud.mensaje_label.hide()

	# ---------- 4. Checkpoint ----------
	var checkpoint := nivel.get_node("Checkpoints/Checkpoint1") as Area3D
	await _teletransportar(jugador, checkpoint.global_position + Vector3(1.0, 0.1, 1.0), -60, -18)
	await _esperar(0.5)
	_comprobar(not NivelScript.checkpoint.is_empty(), "al pasar por la bandera se guarda el checkpoint")
	_comprobar(checkpoint.activo, "la bandera se activa")
	await _esperar(0.3)
	await _capturar("checkpoint")

	# ---------- 5. Tramos del nivel (capturas de juego) ----------
	nivel.hud.mensaje_label.hide()
	for t in [["tramo_tomates", Vector3(42.5, 2.5, 2.0), -90, -22, 0.6], ["tramo_barras", Vector3(66.5, 2.5, -2.5), -75, -20, 0.8],
			["tramo_moviles", Vector3(89.0, 2.5, 0.0), -90, -16, 1.2], ["tramo_martillos", Vector3(126.5, 6.5, 0.0), -90, -14, 0.7],
			["tramo_chiles", Vector3(156.5, 6.5, -1.5), -90, -24, 0.9], ["tramo_fragiles", Vector3(180.0, 6.5, 0.0), -90, -18, 0.7],
			["tramo_ascenso", Vector3(212.5, 6.5, 0.0), -90, -18, 0.7], ["tramo_meta", Vector3(239.5, 12.5, 0.0), -90, -14, 0.7]]:
		await _teletransportar(jugador, t[1], t[2], t[3])
		await _esperar(t[4])
		await _capturar(t[0])

	# ---------- 6. Pisotón a un tomate ----------
	var tomate := nivel.get_node("Villanos/Patrulla1") as CharacterBody3D
	await _teletransportar(jugador, tomate.global_position + Vector3(0, 2.2, 0), -90, -20)
	jugador.velocity = Vector3(0, -6, 0)
	await _esperar(0.5)
	_comprobar(tomate == null or not is_instance_valid(tomate) or tomate.muerto, "caer sobre un tomate lo elimina")
	_comprobar(nivel.eliminados.size() == 1, "el nivel apunta al villano eliminado")
	# Un segundo checkpoint guarda el estado con el tomate ya eliminado
	var checkpoint2 := nivel.get_node("Checkpoints/Checkpoint2") as Area3D
	await _teletransportar(jugador, checkpoint2.global_position + Vector3(-1.0, 0.1, -1.0), -90, -18)
	await _esperar(0.4)
	_comprobar(NivelScript.checkpoint.get("ruta", "") == "Checkpoints/Checkpoint2", "el checkpoint 2 sustituye al 1")

	# ---------- 7. Empujón de un martillo ----------
	var martillo := nivel.get_node("Trampas/Martillo1") as Node3D
	var cabeza := martillo.get_node("Pivote/Cabeza") as Node3D
	await _esperar(0.2)
	var empujado := false
	for intento in 60:
		if absf(martillo.pivote.rotation.x) < 0.25:
			break
		await get_tree().physics_frame
	var pos_cabeza := cabeza.global_position
	await _teletransportar(jugador, Vector3(pos_cabeza.x, 6.5, pos_cabeza.z), -90, -20)
	for intento in 90:
		await get_tree().physics_frame
		if jugador.sin_control > 0.0:
			empujado = true
			break
	_comprobar(empujado, "el martillo empuja al jugador")

	# ---------- 7b. Plataforma móvil: el jugador viaja con ella ----------
	var movil := nivel.get_node("Plataformas/Movil1") as AnimatableBody3D
	await _teletransportar(jugador, movil.global_position + Vector3(0, 0.5, 0), -90, -20)
	await _esperar(0.3)
	var x_antes := jugador.global_position.x
	var dx_plataforma := movil.global_position.x
	await _esperar(0.8)
	dx_plataforma = movil.global_position.x - dx_plataforma
	var dx_jugador := jugador.global_position.x - x_antes
	_comprobar(absf(dx_plataforma) > 0.5 and absf(dx_jugador - dx_plataforma) < 0.6,
		"el jugador viaja con la plataforma móvil (plataforma %.2f, jugador %.2f)" % [dx_plataforma, dx_jugador])
	# ---------- 7c. Plataforma frágil: se desmorona al pisarla y vuelve ----------
	var fragil := nivel.get_node("Plataformas/Fragil1") as StaticBody3D
	await _teletransportar(jugador, fragil.global_position + Vector3(0, 0.5, 0), -90, -20)
	await _esperar(0.3)
	_comprobar(fragil.activada, "pisar la plataforma frágil la activa")
	await _teletransportar(jugador, Vector3(44, 2.5, 2.5), -90, -20) # fuera antes de caer con ella (lejos de las barras)
	await _esperar(1.2)
	_comprobar(fragil.collision_layer == 0, "la plataforma frágil se desmorona")
	await _esperar(3.5)
	_comprobar(fragil.collision_layer == 1 and fragil.visible, "la plataforma frágil reaparece")

	# ---------- 8. Pausa ----------
	await _teletransportar(jugador, Vector3(43, 2.5, 2.5), -90, -20)
	await _esperar(0.4)
	nivel._pausar()
	await _esperar(0.5)
	_comprobar(get_tree().paused, "el árbol se pausa")
	await _capturar("pausa")
	var pausa := _hijo_con_senal(nivel, "continuar")
	pausa._on_boton_ajustes_pressed()
	await _esperar(0.4)
	_comprobar(pausa.ajustes != null and not pausa.panel.visible, "la pausa abre el panel de ajustes")
	await _capturar("pausa_ajustes")
	pausa._cerrar_ajustes()
	await _esperar(0.2)
	_comprobar(pausa.ajustes == null and pausa.panel.visible, "al cerrar los ajustes vuelve el menú de pausa")
	nivel._reanudar(pausa)
	await _esperar(0.3)

	# ---------- 9. Meta y menú final (sin guardar récord) ----------
	var meta := nivel.get_node("Meta") as Area3D
	meta.nivel_completado.disconnect(nivel._on_nivel_completado)
	meta.animacion_terminada.disconnect(nivel._mostrar_menu_final)
	await _teletransportar(jugador, meta.global_position + Vector3(-5.0, 0.1, 0), -90, -16)
	Input.action_press("mover_adelante")
	await _esperar(1.0)
	Input.action_release("mover_adelante")
	_comprobar(meta.terminado, "cruzar la portería activa la meta")
	await _esperar(1.1)
	await _capturar("meta_celebracion")
	await _esperar(1.0)
	var menu := MENU_FINAL_SCENE.instantiate()
	nivel.add_child(menu)
	menu.mostrar(470, 470, 254.0, 3, true, {"puntos": 470, "tiempo": 254.0, "partidas": 1}, {"puntos": true, "tiempo": false})
	await _esperar(0.7)
	await _capturar("menu_final")
	menu.queue_free()
	await _esperar(0.2)
	# Le devolvemos el control al jugador
	jugador.controlable = true
	jugador.set_physics_process(true)
	jugador.modelo.position = Vector3.ZERO
	jugador.modelo.rotation = Vector3.ZERO
	jugador.modelo.scale = Vector3.ONE

	# ---------- 10. Mapa del nivel ----------
	await _capturar_mapa(nivel, jugador, "mapa", Vector3(125, 6, 0), 150.0, 4, 64.0, 36.0,
		[[6, "1 Salida"], [27, "2 Islas"], [52, "3 Tomates"], [78, "4 Barras"], [108, "5 Moviles"],
		[139, "6 Martillos"], [168, "7 Chiles"], [201, "8 Fragiles"], [226, "9 Ascenso"], [244, "10 Meta"]], 30.0, -14.5)

	# ---------- 11. Pinchos: derrota (recarga el nivel) ----------
	var pinchos := nivel.get_node("Trampas/Pinchos1") as Node3D
	await _teletransportar(jugador, pinchos.global_position + Vector3(0, 0.1, 0), -90, -20)
	await _esperar(0.6)
	_comprobar(nivel.terminado, "tocar los pinchos cuenta como derrota")
	await _esperar(0.7)
	await _capturar("derrota")
	await _esperar(2.6)
	nivel = get_tree().current_scene
	_comprobar(nivel != null and nivel.has_method("perder") and not nivel.terminado, "tras perder se recarga el nivel")
	_comprobar(NivelScript.muertes == 1, "se cuenta la muerte")
	jugador = nivel.get_node("Jugador")
	_comprobar(jugador.global_position.distance_to(NivelScript.checkpoint.posicion) < 2.0, "se reaparece en el checkpoint")
	_comprobar(nivel.score == int(NivelScript.checkpoint.puntos), "se conservan los puntos del checkpoint al reaparecer (score=%d)" % nivel.score)
	_comprobar(nivel.get_node_or_null("Villanos/Patrulla1") == null, "el tomate aplastado no vuelve")
	_comprobar(nivel.get_node_or_null("Coleccionables/Nacho1") == null, "los nachos recogidos no vuelven")


# =====================================================================
#  Nivel 2
# =====================================================================

func _nivel2() -> void:
	NivelScript.partida_iniciada = true
	NivelScript.checkpoint = {}
	NivelScript.muertes = 0
	NivelScript.tiempo_intentos_previos = 0.0
	get_tree().change_scene_to_file(RUTA_NIVEL2)
	await _esperar(1.0)
	var nivel := get_tree().current_scene
	_comprobar(nivel != null and nivel.nivel_id == "nivel2", "el nivel 2 carga")
	var jugador: CharacterBody3D = nivel.get_node("Jugador")
	await _esperar(0.3)
	await _capturar("n2_salida")

	# ---------- Trampolín ----------
	var trampolin := nivel.get_node("Mecanismos/Trampolin1") as Node3D
	await _teletransportar(jugador, trampolin.global_position + Vector3(0, 1.2, 0), -90, -18)
	jugador.velocity = Vector3(0, -3, 0)
	await _esperar(0.35)
	_comprobar(jugador.velocity.y > 8.0 or jugador.global_position.y > 2.5, "el trampolín lanza al jugador (vy=%.1f, y=%.1f)" % [jugador.velocity.y, jugador.global_position.y])
	await _esperar(0.2)
	(nivel.hud as CanvasLayer).mensaje_label.visible = false # el rótulo del nivel aún se está desvaneciendo
	await _capturar("n2_trampolin")

	# ---------- Cinta transportadora ----------
	var cinta := nivel.get_node("Mecanismos/Cinta1") as StaticBody3D
	await _teletransportar(jugador, cinta.global_position + Vector3(-2.5, 0.5, 0), -90, -22)
	await _esperar(0.3)
	var x0 := jugador.global_position.x
	await _esperar(1.0)
	_comprobar(jugador.global_position.x - x0 > 2.0, "la cinta arrastra al jugador (%.2f m en 1 s)" % (jugador.global_position.x - x0))
	await _teletransportar(jugador, Vector3(30.5, 5.1, 2.0), -90, -20)
	await _esperar(0.5)
	await _capturar("n2_cintas")

	# ---------- Bumpers ----------
	var bumper := nivel.get_node("Mecanismos/Bumper1") as Node3D
	await _teletransportar(jugador, bumper.global_position + Vector3(-1.9, 0.1, 0), -90, -20)
	var rebotado := false
	Input.action_press("mover_adelante")
	for intento in 90:
		await get_tree().physics_frame
		if jugador.sin_control > 0.0:
			rebotado = true
			break
	Input.action_release("mover_adelante")
	_comprobar(rebotado, "el bumper rebota al jugador")
	await _teletransportar(jugador, Vector3(66.5, 5.1, 0.0), -90, -22)
	await _esperar(0.5)
	await _capturar("n2_bumpers")

	# ---------- Puertas ----------
	var puertas := nivel.get_node("Mecanismos/Puertas1") as Node3D
	var falsas: Array = puertas._falsas
	_comprobar(falsas.size() == 2, "el muro tiene 2 puertas falsas")
	var z_de := func(i: int) -> float:
		return -puertas.ancho_total() / 2.0 + puertas.PILAR + puertas.ancho_puerta / 2.0 + i * (puertas.ancho_puerta + puertas.PILAR)
	var solida := 0
	while solida in falsas:
		solida += 1
	# Contra una puerta sólida: no pasa
	await _teletransportar(jugador, Vector3(puertas.global_position.x - 4.0, 5.1, z_de.call(solida)), -90, -14)
	Input.action_press("mover_adelante")
	await _esperar(1.2)
	Input.action_release("mover_adelante")
	_comprobar(jugador.global_position.x < puertas.global_position.x, "una puerta sólida frena al jugador (x=%.1f)" % jugador.global_position.x)
	# Contra una falsa: la rompe y pasa
	await _teletransportar(jugador, Vector3(puertas.global_position.x - 4.0, 5.1, z_de.call(falsas[0])), -90, -14)
	Input.action_press("mover_adelante")
	await _esperar(0.7)
	await _capturar("n2_puertas")
	await _esperar(0.6)
	Input.action_release("mover_adelante")
	_comprobar(jugador.global_position.x > puertas.global_position.x + 1.0, "una puerta falsa se rompe y deja pasar (x=%.1f)" % jugador.global_position.x)

	# ---------- Discos ----------
	var disco := nivel.get_node("Mecanismos/Disco1") as StaticBody3D
	await _teletransportar(jugador, disco.global_position + Vector3(1.8, 0.5, 0), -90, -22)
	await _esperar(0.3)
	var z0 := jugador.global_position.z
	await _esperar(1.0)
	_comprobar(absf(jugador.global_position.z - z0) > 0.7, "el disco arrastra al jugador al girar (%.2f m)" % absf(jugador.global_position.z - z0))
	await _teletransportar(jugador, Vector3(134.8, 5.1, 2.0), 90, -22) # desde la plataforma de después, mirando hacia atrás
	await _esperar(0.5)
	await _capturar("n2_discos")

	# ---------- Ventilador ----------
	var ventilador := nivel.get_node("Mecanismos/Ventilador1") as Node3D
	await _teletransportar(jugador, Vector3(139.0, 5.1, 0.0), -90, -6)
	await _esperar(0.5)
	await _capturar("n2_ventilador")
	await _teletransportar(jugador, ventilador.global_position + Vector3(0, 0.8, 0), -90, -10)
	await _esperar(0.7)
	await _capturar("n2_ventilador_vuelo")
	await _esperar(0.9)
	_comprobar(jugador.global_position.y > ventilador.global_position.y + 4.0, "el ventilador eleva al jugador (y=%.1f)" % jugador.global_position.y)

	# ---------- Rodillo de donas ----------
	var rodillo := nivel.get_node("Mecanismos/Rodillo1") as Node3D
	await _teletransportar(jugador, rodillo.global_position + Vector3(-1.5, 0.1, 4.5), -80, -14)
	await _esperar(2.5)
	_comprobar(rodillo._donas.size() > 0, "el horno lanza donas")
	await _capturar("n2_rodillo")
	# Una dona recién salida del horno, con el jugador plantado en su carril
	var dona: Node3D = rodillo._lanzar_dona()
	await _teletransportar(jugador, rodillo.global_position + Vector3(rodillo.largo - 8.0, 0.1, dona.position.z), 90, -16)
	var golpeado := false
	for intento in 240:
		await get_tree().physics_frame
		if jugador.sin_control > 0.0:
			golpeado = true
			break
	_comprobar(golpeado, "una dona empuja al jugador")

	# ---------- Resto de tramos ----------
	for t in [["n2_caos", Vector3(203.0, 11.1, 0.0), -90, -18, 0.8], ["n2_torre", Vector3(238.2, 11.1, 2.0), -95, -2, 0.7],
			["n2_meta", Vector3(261.5, 21.1, 0.0), -90, -14, 0.7]]:
		await _teletransportar(jugador, t[1], t[2], t[3])
		await _esperar(t[4])
		await _capturar(t[0])

	# ---------- Mapa ----------
	await _capturar_mapa(nivel, jugador, "mapa2", Vector3(136, 10, 0), 165.0, 4, 71.1, 40.0,
		[[6, "1 Salida"], [28, "2 Trampolin"], [49, "3 Cintas"], [79, "4 Bumpers"], [100, "5 Puertas"], [121, "6 Discos"],
		[152, "7 Ventiladores"], [185, "8 Donas"], [219, "9 Caos"], [246, "10 Torre"], [266, "11 Meta"]], 40.0, -16.5)



# =====================================================================
#  Menú principal
# =====================================================================

func _menu() -> void:
	get_tree().change_scene_to_file(RUTA_MENU)
	await _esperar(1.2)
	var menu := get_tree().current_scene
	_comprobar(menu != null and menu.has_method("_on_modo"), "el menú principal carga")
	_comprobar(menu.modos_box.get_child_count() == Partida.MODOS.size(), "el menú muestra los %d modos" % Partida.MODOS.size())
	await _capturar("menu_modos")
	menu._mostrar_niveles(true)
	await _esperar(0.4)
	_comprobar(menu.niveles_grid.get_child_count() == Partida.NIVELES.size(), "la lista de niveles tiene %d tarjetas" % Partida.NIVELES.size())
	await _capturar("menu_niveles")
	menu._mostrar_niveles(false)
	await _esperar(0.2)
	await _ajustes(menu)
	# Comprobar que todas las escenas del catálogo existen
	for n in Partida.NIVELES:
		_comprobar(ResourceLoader.exists(n.escena), "existe la escena de %s" % n.nombre)
	for m in Partida.MODOS:
		if m.escena != "":
			_comprobar(ResourceLoader.exists(m.escena), "existe la escena del modo %s" % m.nombre)


# ---------- Ajustes: panel, buses de audio, guardado y recarga ----------
func _ajustes(menu: Node) -> void:
	var originales: Dictionary = Ajustes.valores()
	_comprobar(AudioServer.get_bus_index("Musica") != -1 and AudioServer.get_bus_index("Efectos") != -1,
		"existen los buses de audio Musica y Efectos")
	menu._on_boton_ajustes_pressed()
	await _esperar(0.5)
	var panel: Control = menu.ajustes
	_comprobar(panel != null and not menu.modos_box.visible, "el botón Ajustes abre el panel y esconde los modos")
	await _capturar("menu_ajustes")
	panel.deslizador_musica.value = 50
	panel._on_invertir()
	panel._on_calidad()
	await _esperar(0.1)
	var db := AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Musica"))
	_comprobar(is_equal_approx(Ajustes.volumen_musica, 0.5) and absf(db - linear_to_db(0.5)) < 0.01,
		"el deslizador de música baja el bus Musica a -6 dB (%.2f dB)" % db)
	_comprobar(Ajustes.invertir_camara != bool(originales.invertir_camara), "el botón invierte la cámara")
	_comprobar(Ajustes.calidad == (int(originales.calidad) + 1) % Ajustes.CALIDADES.size()
		and is_equal_approx(Graficos.altura_maxima, float(Ajustes.CALIDADES[Ajustes.calidad].altura)),
		"la calidad gráfica cambia la altura máxima del render 3D (%d px)" % int(Graficos.altura_maxima))
	# Lo guardado se recupera del disco
	var cambiados: Dictionary = Ajustes.valores()
	Ajustes.poner(originales)
	Ajustes.cargar()
	_comprobar(Ajustes.valores() == cambiados, "los ajustes se guardan en user://ajustes.cfg y se vuelven a cargar")
	panel._on_volver()
	await _esperar(0.3)
	_comprobar(menu.ajustes == null and menu.modos_box.visible, "Volver cierra el panel y vuelven los modos")
	# Dejar los ajustes del jugador como estaban
	Ajustes.poner(originales)
	Ajustes.aplicar(false)
	Ajustes.guardar()


# =====================================================================
#  Niveles 3, 4 y 5
# =====================================================================

func _cargar_nivel(indice: int) -> Node:
	NivelScript.partida_iniciada = true
	NivelScript.checkpoint = {}
	NivelScript.muertes = 0
	NivelScript.tiempo_intentos_previos = 0.0
	get_tree().change_scene_to_file(Partida.NIVELES[indice].escena)
	await _esperar(1.2)
	var nivel := get_tree().current_scene
	_comprobar(nivel != null and nivel.nivel_id == Partida.NIVELES[indice].id, "el nivel %d carga" % (indice + 1))
	return nivel


func _nivel3() -> void:
	var nivel := await _cargar_nivel(2)
	var jugador: CharacterBody3D = nivel.get_node("Jugador")
	await _esperar(0.3)
	await _capturar("n3_salida")
	# ---------- Hielo: cuesta frenar ----------
	var hielo := nivel.get_node("Plataformas/Hielo1") as StaticBody3D
	await _teletransportar(jugador, hielo.global_position + Vector3(-6.0, 0.7, 0), -90, -20)
	await _esperar(0.4)
	_comprobar(jugador.en_hielo, "el jugador detecta que pisa hielo")
	Input.action_press("mover_adelante")
	await _esperar(0.8)
	Input.action_release("mover_adelante")
	var v_al_soltar := Vector2(jugador.velocity.x, jugador.velocity.z).length()
	await _esperar(0.5)
	var v_despues := Vector2(jugador.velocity.x, jugador.velocity.z).length()
	_comprobar(v_despues > v_al_soltar * 0.5 and v_despues > 1.5, "en el hielo sigue deslizando al soltar (%.1f -> %.1f m/s)" % [v_al_soltar, v_despues])
	await _capturar("n3_hielo")
	# ---------- Carámbano: cae al pasar por debajo ----------
	var carambano := nivel.get_node("Trampas/Carambano1") as Node3D
	await _teletransportar(jugador, carambano.global_position + Vector3(-3.5, 0.1, 0), -90, -8)
	await _esperar(0.4)
	await _capturar("n3_carambanos")
	await _teletransportar(jugador, carambano.global_position + Vector3(-0.5, 0.1, 0), -90, -8)
	await _esperar(0.3)
	_comprobar(carambano._activo, "pasar bajo el carámbano lo suelta")
	await _teletransportar(jugador, carambano.global_position + Vector3(6.0, 0.1, 2.5), -90, -8)
	await _esperar(1.2)
	_comprobar(not carambano._pincho.visible or carambano._pincho.position.y < carambano.altura - 1.0, "el carámbano cae")
	# ---------- Intermitentes ----------
	var inter := nivel.get_node("Plataformas/Intermitente1") as StaticBody3D
	var estados := {}
	for i in 150:
		await get_tree().physics_frame
		estados[inter.collision_layer] = true
	_comprobar(estados.has(0) and estados.has(1), "la plataforma intermitente aparece y desaparece")
	await _teletransportar(jugador, Vector3(107.5, 3.7, 0.0), -90, -14)
	await _esperar(0.5)
	await _capturar("n3_intermitentes")
	# ---------- Cañones de nieve ----------
	var lanzador := nivel.get_node("Trampas/Lanzador1") as Node3D
	await _teletransportar(jugador, Vector3(142.5, 3.7, 0.0), -90, -14)
	var vuelo := await _seguir_proyectiles(lanzador, 200)
	_comprobar(vuelo.disparos > 0, "los cañones disparan bolas de nieve (%d en vuelo)" % vuelo.disparos)
	_comprobar(vuelo.altura_centro < 1.8, "la bola cruza el centro del camino a la altura del jugador (%.2f m)" % vuelo.altura_centro)
	await _capturar("n3_nieve")
	# Parado en medio del camino, delante del cañón, la bola tiene que golpearlo
	await _teletransportar(jugador, Vector3(148.0, 3.7, 0.0), -90, -14)
	var golpeado := false
	var cerca := 99.0      # distancia mínima bola–jugador (diagnóstico si falla)
	var bolas := 0
	for i in 420:   # 7 s: al menos dos disparos (uno cada 2,4 s), por si el primero ya iba de salida
		await get_tree().physics_frame
		if jugador.sin_control > 0.0:
			golpeado = true
			break
		bolas = maxi(bolas, lanzador._proyectiles.size())
		for p in lanzador._proyectiles:
			cerca = minf(cerca, (p[0] as Node3D).global_position.distance_to(jugador.global_position + Vector3(0, 0.9, 0)))
	_comprobar(golpeado, "una bola de nieve que llega al jugador lo empuja (bolas %d, mínima distancia %.2f m, jugador en %s, fps %d)"
		% [bolas, cerca, jugador.global_position.snappedf(0.01), Engine.get_frames_per_second()])
	await _teletransportar(jugador, Vector3(178.5, 3.7, 0.0), -90, -16)
	await _esperar(0.7)
	await _capturar("n3_lago")
	await _teletransportar(jugador, Vector3(216.5, 3.7, 0.0), -90, -4)
	await _esperar(0.7)
	await _capturar("n3_subida")
	await _capturar_mapa(nivel, jugador, "mapa3", Vector3(130, 7, 0), 160.0, 4, 68.0, 38.0,
		[[6, "1 Salida"], [23, "2 Hielo"], [55, "3 Carambanos"], [88, "4 Islas"], [122, "5 Intermitentes"],
		[158, "6 Nieve"], [196, "7 Lago"], [232, "8 Subida"], [256, "9 Meta"]], 34.0, -15.5)


func _nivel4() -> void:
	var nivel := await _cargar_nivel(3)
	var jugador: CharacterBody3D = nivel.get_node("Jugador")
	await _esperar(0.3)
	await _capturar("n4_salida")
	# ---------- Placa caliente: lanza al jugador cuando está roja ----------
	var placa := nivel.get_node("Trampas/Placa1") as StaticBody3D
	await _teletransportar(jugador, placa.global_position + Vector3(0, 0.6, 0), -90, -16)
	var lanzado := false
	for i in 330: # hasta 5.5 s: más de un ciclo
		await get_tree().physics_frame
		if jugador.sin_control > 0.0 and jugador.velocity.y > 5.0:
			lanzado = true
			break
	_comprobar(lanzado, "la placa caliente lanza al jugador hacia arriba")
	await _teletransportar(jugador, Vector3(12.5, 0.1, 0.0), -90, -14)
	# esperar a que alguna placa esté caliente para la foto
	for i in 300:
		await get_tree().physics_frame
		if placa._caliente:
			break
	await _capturar("n4_placas")
	# ---------- Llamarada: muerte si está encendida ----------
	var llama := nivel.get_node("Trampas/Llamarada1") as Node3D
	await _teletransportar(jugador, Vector3(43.0, 0.1, 2.5), -90, -14)
	for i in 300:
		await get_tree().physics_frame
		if llama._encendida:
			break
	await _capturar("n4_llamaradas")
	var meta := nivel.get_node("Meta") as Area3D
	meta.nivel_completado.disconnect(nivel._on_nivel_completado)
	meta.animacion_terminada.disconnect(nivel._mostrar_menu_final)
	# Entramos en la llama encendida: debe contar como derrota (recarga el nivel)
	await _teletransportar(jugador, llama.global_position + Vector3(0, 0.1, 0), -90, -14)
	for i in 300:
		await get_tree().physics_frame
		if nivel.terminado:
			break
	_comprobar(nivel.terminado, "tocar una llamarada encendida es derrota")
	await _esperar_recarga(nivel)
	nivel = get_tree().current_scene
	jugador = nivel.get_node("Jugador")
	_comprobar(nivel.nivel_id == "nivel4" and not nivel.terminado, "tras la llamarada se recarga el nivel 4")
	# ---------- Albóndigas y la sartén ----------
	nivel = get_tree().current_scene
	jugador = nivel.get_node("Jugador")
	# Fotos desde el borde de la plataforma anterior (x 76.5 y 120.5 caen en los huecos entre tramos)
	await _teletransportar(jugador, Vector3(73.0, 0.1, 2.2), -90, -12)
	await _esperar(2.8)
	await _capturar("n4_cintas")
	await _teletransportar(jugador, Vector3(118.5, 0.1, 0.0), -90, -18)
	await _esperar(0.8)
	await _capturar("n4_sarten")
	# Para la foto del puente el jugador se queda en la plataforma del checkpoint 3 (fuera del alcance de las albóndigas)
	await _teletransportar(jugador, Vector3(167.0, 5.1, 0.0), -90, -10)
	# Las albóndigas del puente tienen que cruzarlo a la altura de Ahuacaty, no por encima de su cabeza
	var vuelo := await _seguir_proyectiles(nivel.get_node("Trampas/Lanzador3") as Node3D, 180)
	_comprobar(vuelo.disparos > 0, "los cañones del puente disparan albóndigas (%d en vuelo)" % vuelo.disparos)
	_comprobar(vuelo.altura_centro < 1.8, "la albóndiga cruza el centro del puente a la altura del jugador (%.2f m)" % vuelo.altura_centro)
	_comprobar(vuelo.bote_centro, "la albóndiga da el primer bote sobre el puente (|z| = %.1f m)" % vuelo.z_bote)
	await _capturar("n4_puente")
	nivel = get_tree().current_scene
	jugador = nivel.get_node("Jugador")
	await _teletransportar(jugador, Vector3(219.5, 8.1, 0.0), -90, -6)
	await _esperar(0.7)
	await _capturar("n4_subida")
	await _capturar_mapa(nivel, jugador, "mapa4", Vector3(130, 8, 0), 160.0, 4, 68.0, 38.0,
		[[6, "1 Salida"], [24, "2 Placas"], [58, "3 Llamaradas"], [96, "4 Cintas"], [143, "5 Sarten"],
		[170, "6 Subida"], [201, "7 Puente"], [233, "8 Placas al cielo"], [256, "9 Meta"]], 34.0, -15.5)


func _nivel5() -> void:
	var nivel := await _cargar_nivel(4)
	var jugador: CharacterBody3D = nivel.get_node("Jugador")
	var fuegos := nivel.get_node_or_null("FuegosArtificiales")
	_comprobar(fuegos != null, "el nivel 5 tiene fuegos artificiales")
	_comprobar(nivel.get_node("Entorno").noche, "el nivel 5 es nocturno")
	await _esperar(0.3)
	await _capturar("n5_salida")
	await _teletransportar(jugador, Vector3(43.0, 0.1, 0.0), -90, -10)
	await _esperar(2.6)
	await _capturar("n5_hielo")
	await _teletransportar(jugador, Vector3(87.0, 3.1, 0.0), -90, -12)
	await _esperar(1.5)
	await _capturar("n5_placas")
	await _teletransportar(jugador, Vector3(168.0, 3.1, 0.0), -90, -12)
	await _esperar(2.0)
	await _capturar("n5_puertas")
	await _teletransportar(jugador, Vector3(246.5, 3.1, 0.0), -90, -4)
	await _esperar(2.4)
	await _capturar("n5_torre")
	await _teletransportar(jugador, Vector3(285.5, 25.1, 0.0), -90, -10)
	await _esperar(2.5)
	await _capturar("n5_meta")
	await _capturar_mapa(nivel, jugador, "mapa5", Vector3(150, 10, 0), 185.0, 4, 76.0, 42.0,
		[[6, "1 Salida"], [25, "2 Barras"], [63, "3 Hielo"], [105, "4 Placas"], [144, "5 Discos"],
		[187, "6 Puertas"], [228, "7 Canones"], [266, "8 Torre"], [291, "9 Meta"]], 38.0, -17.0)


# =====================================================================
#  Minijuegos
# =====================================================================

func _galletas() -> void:
	get_tree().change_scene_to_file("res://escenas/galletas.tscn")
	await _esperar(0.8)
	var juego := get_tree().current_scene
	_comprobar(juego != null and juego.modo_id == "galletas", "el piso de galletas carga")
	_comprobar(juego.galletas.size() > 200, "hay %d galletas en 3 pisos" % juego.galletas.size())
	await _capturar("galletas_inicio")
	await _esperar(4.2) # cuenta atrás
	_comprobar(juego.empezado, "la partida empieza tras la cuenta atrás")
	var jugador: CharacterBody3D = juego.get_node("Jugador")
	var vivas_antes: int = juego.vivas
	Input.action_press("mover_adelante")
	await _esperar(1.5)
	Input.action_release("mover_adelante")
	await _esperar(1.0)
	_comprobar(juego.vivas < vivas_antes, "las galletas pisadas se desmoronan (%d -> %d)" % [vivas_antes, juego.vivas])
	jugador.pivote.rotation_degrees.x = -40
	await _esperar(0.3)
	await _capturar("galletas_jugando")
	# Caer al segundo piso
	await _teletransportar(jugador, Vector3(0, -juego.separacion_pisos + 0.6, 0), -90, -24)
	await _esperar(0.8)
	await _capturar("galletas_piso2")
	# Caer a la baba termina la partida
	await _teletransportar(jugador, Vector3(0, -juego.separacion_pisos * 2 - 7.0, 0), -90, -24)
	await _esperar(0.6)
	_comprobar(juego.terminado, "caer a la baba termina la partida")
	await _esperar(3.2)
	var menu := _hijo_con_senal(juego, "volver_al_inicio")
	_comprobar(menu != null, "aparece el resumen de la partida")
	await _capturar("galletas_final")


func _fiebre() -> void:
	get_tree().change_scene_to_file("res://escenas/fiebre.tscn")
	await _esperar(0.8)
	var juego := get_tree().current_scene
	_comprobar(juego != null and juego.modo_id == "fiebre", "la fiebre de nachos carga")
	await _esperar(4.2) # cuenta atrás
	_comprobar(juego.empezado, "la fiebre empieza tras la cuenta atrás")
	_comprobar(juego.get_node("Coleccionables").get_child_count() >= juego.nachos_simultaneos, "hay %d nachos en la arena" % juego.get_node("Coleccionables").get_child_count())
	_comprobar(juego.get_node("Villanos").get_child_count() == 1, "la primera oleada trae un chile")
	var jugador: CharacterBody3D = juego.get_node("Jugador")
	# Recoger un nacho: aparece otro
	var nacho := juego.get_node("Coleccionables").get_child(0) as Area3D
	var antes: int = juego.get_node("Coleccionables").get_child_count()
	await _teletransportar(jugador, nacho.global_position + Vector3(0, 0.1, 0), -90, -22)
	await _esperar(0.5)
	# Los nachos salen en sitios al azar: a veces el de reemplazo aparece encima del jugador y recoge dos
	_comprobar(juego.nachos >= 1 and juego.score >= 10 * juego.nachos, "recoger un nacho suma puntos (nachos=%d, score=%d)" % [juego.nachos, juego.score])
	_comprobar(juego.get_node("Coleccionables").get_child_count() >= antes, "al recoger un nacho aparece otro")
	await _teletransportar(jugador, Vector3(-9.0, 0.1, 0.0), -90, -26)
	await _esperar(0.4)
	await _capturar("fiebre_jugando")
	# Un chile atrapa: penalización de tiempo, no muerte
	var restante_antes: float = juego.restante
	var chile := juego.get_node("Villanos").get_child(0) as CharacterBody3D
	await _teletransportar(jugador, chile.global_position + Vector3(0.6, 0.1, 0), -90, -22)
	for i in 60:
		await get_tree().physics_frame
		if juego.restante < restante_antes - 4.0:
			break
	_comprobar(not juego.terminado and juego.restante < restante_antes - 4.0, "un chile quita %d s en vez de matar" % int(juego.penalizacion))
	# Adelantar el reloj: fin de la partida
	juego.restante = 1.2
	await _esperar(1.6)
	_comprobar(juego.terminado, "al acabar el tiempo termina la partida")
	await _esperar(3.8)
	await _capturar("fiebre_final")


# ---------- Mapa: vista isométrica y cenital por tramos ----------

func _capturar_mapa(nivel: Node, jugador: Node3D, prefijo: String, centro: Vector3, tam_iso: float,
		tramos: int, ancho_tramo: float, alto_tramo: float, nombres: Array, altura_rotulo: float, z_rotulo: float) -> void:
	var decoracion := nivel.get_node_or_null("Entorno/Decoracion") as Node3D
	var entorno := nivel.get_node("Entorno/WorldEnvironment") as WorldEnvironment
	var sol := nivel.get_node("Entorno/Sol") as DirectionalLight3D
	var rotacion_sol := sol.rotation
	entorno.environment.fog_enabled = false
	entorno.environment.glow_enabled = false   # sin brillo los blancos no se queman en los mapas
	var hud := nivel.hud as CanvasLayer
	hud.visible = false
	var camara := Camera3D.new()
	camara.far = 1200.0
	nivel.add_child(camara)
	camara.current = true
	# Vista isométrica de todo el circuito (ortográfica, desde el lado +Z), sin decorado
	if decoracion:
		decoracion.visible = false
	jugador.visible = false
	camara.projection = Camera3D.PROJECTION_ORTHOGONAL
	camara.size = tam_iso
	camara.global_position = centro + Vector3(0, 200.0 * sin(deg_to_rad(38)), 200.0 * cos(deg_to_rad(38)))
	camara.look_at(centro)
	await _esperar(0.25)
	await _capturar(prefijo + "_isometrico")
	# Tramos cenitales con sol casi vertical y rótulos
	sol.rotation_degrees = Vector3(-74, 20, 0)
	var rotulos: Array[Node] = []
	for n in nombres:
		var rotulo := Label3D.new()
		rotulo.text = n[1]
		rotulo.font_size = 110
		rotulo.pixel_size = 0.02 * (alto_tramo / 36.0)
		rotulo.outline_size = 24
		rotulo.modulate = Color(1, 1, 1)
		rotulo.outline_modulate = Color(0.25, 0.1, 0.3)
		rotulo.rotation_degrees = Vector3(-90, 0, 0)
		rotulo.position = Vector3(n[0], altura_rotulo, z_rotulo)
		nivel.add_child(rotulo)
		rotulos.append(rotulo)
	camara.rotation_degrees = Vector3(-90, 0, 0)
	camara.size = alto_tramo
	for i in tramos:
		camara.global_position = Vector3(ancho_tramo / 2.0 + ancho_tramo * i, 70.0, 0.0)
		await _esperar(0.25)
		await _capturar("%s_tramo%d" % [prefijo, i + 1])
	for r in rotulos:
		r.queue_free()
	camara.queue_free()
	sol.rotation = rotacion_sol
	entorno.environment.fog_enabled = true
	entorno.environment.glow_enabled = true
	if decoracion:
		decoracion.visible = true
	jugador.visible = true
	hud.visible = true
	var cam_jugador := jugador.get_node("PivoteCamara/SpringArm3D/Camera3D") as Camera3D
	cam_jugador.current = true
	await _esperar(0.2)


# =====================================================================
#  Multijugador en línea: sala local + un cliente de prueba en el mismo proceso
# =====================================================================
const PUERTO_PRUEBA := 7799


# Un cliente más en este mismo proceso: una rama /root/<nombre> con su propia
# MultiplayerAPI y una copia de red.gd dentro (como hace la sala local con el servidor).
func _cliente_prueba(nombre: String, clave: String) -> Node:
	var rama := Node.new()
	rama.name = "Cliente" + nombre
	rama.process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().root.add_child(rama)
	var api := SceneMultiplayer.new()
	get_tree().set_multiplayer(api, rama.get_path())
	var cliente: Node = load("res://escenas/red.gd").new()
	cliente.name = "Red"
	rama.add_child(cliente)
	cliente.set_meta("motivos", [])
	cliente.conexion_cambiada.connect(func(_estado: int, motivo: String) -> void:
		if motivo != "":
			(cliente.get_meta("motivos") as Array).append(motivo))
	cliente.conectar("127.0.0.1", PUERTO_PRUEBA, nombre, clave)
	return cliente


func _cerrar_cliente_prueba(cliente: Node) -> void:
	if cliente == null or not is_instance_valid(cliente):
		return
	var rama := cliente.get_parent()
	cliente.cerrar()
	get_tree().set_multiplayer(null, rama.get_path())
	rama.queue_free()


func _en_linea() -> void:
	get_tree().change_scene_to_file(RUTA_MENU)
	await _esperar(1.0)
	var menu := get_tree().current_scene
	# ---------- 1. Sala local (solo loopback) y el anfitrión dentro ----------
	var error: Error = Red.crear_sala_local("Erick", "guacamole", false, PUERTO_PRUEBA)
	_comprobar(error == OK, "se abre una sala local en 127.0.0.1:%d" % PUERTO_PRUEBA)
	await _esperar_hasta(func() -> bool: return Red.en_linea(), 4.0)
	_comprobar(Red.en_linea() and Red.soy_anfitrion() and Red.mi_nombre == "Erick", "el creador de la sala entra y es el anfitrión")
	# ---------- 2. Sin la clave no se entra ----------
	var intruso := _cliente_prueba("Intruso", "otra-clave")
	await _esperar_hasta(func() -> bool: return intruso.ultimo_motivo != "", 4.0)
	_comprobar("clave" in intruso.ultimo_motivo.to_lower() and intruso.conexion == Red.Conexion.DESCONECTADO and Red.jugadores.size() == 1,
		"con la clave equivocada el servidor rechaza al cliente (%s)" % (intruso.ultimo_motivo if intruso.ultimo_motivo != "" else "sin respuesta"))
	_cerrar_cliente_prueba(intruso)
	# ---------- 3. Entra el rival ----------
	var rival := _cliente_prueba("Rival", "guacamole")
	await _esperar_hasta(func() -> bool: return rival.conexion == Red.Conexion.CONECTADO and Red.jugadores.size() == 2, 4.0)
	_comprobar(Red.jugadores.size() == 2 and rival.jugadores.size() == 2, "los dos clientes ven a los 2 jugadores de la sala")
	_comprobar(not Red.soy_anfitrion() or Red.anfitrion == Red.mi_id, "el anfitrión sigue siendo el primero que entró")
	menu._on_modo("en_linea")
	await _esperar(0.5)
	_comprobar(menu.lobby != null and menu.lobby.lista_jugadores.get_child_count() == 2, "el panel del lobby lista a los 2 jugadores")
	await _capturar("lobby")
	# ---------- 4. El anfitrión elige nivel y empieza ----------
	Red.elegir_nivel(2)
	await _esperar_hasta(func() -> bool: return rival.nivel_indice == 2 and Red.nivel_indice == 2, 2.0)
	_comprobar(Red.nivel_indice == 2 and rival.nivel_indice == 2, "el anfitrión elige el nivel y todos lo ven (anfitrión %d, rival %d, anfitrión_id %d, mi_id %d)" % [Red.nivel_indice, rival.nivel_indice, Red.anfitrion, Red.mi_id])
	Red.elegir_nivel(0)
	await _esperar(0.2)
	Red.empezar_carrera()
	var hay_nivel := func() -> bool:
		var n := get_tree().current_scene
		return n != null and n.get("nivel_id") == "nivel1" and n.is_node_ready()
	await _esperar_hasta(hay_nivel, 6.0)
	var nivel := get_tree().current_scene
	_comprobar(hay_nivel.call() and nivel.en_linea and nivel.esperando_salida, "el nivel 1 carga en modo en línea y espera la salida")
	_comprobar(rival.estado == Red.Estado.CARGANDO, "el rival recibió el comienzo de la carrera")
	var jugador: CharacterBody3D = nivel.get_node("Jugador")
	_comprobar(not jugador.controlable, "antes de la salida el jugador está congelado")
	await _esperar(0.4)
	await _capturar("online_espera")
	rival._listo_para_salir.rpc_id(1) # el rival ya cargó
	await _esperar_hasta(func() -> bool: return Red.salida_dada, 3.0)
	_comprobar(Red.salida_dada and rival.salida_dada, "cuando todos cargan, el servidor da la salida")
	await _esperar(0.35)
	await _capturar("online_cuenta")
	await _esperar(3.3)
	_comprobar(not nivel.esperando_salida and jugador.controlable, "tras la cuenta atrás el jugador puede moverse")
	# ---------- 5. El fantasma del rival ----------
	var pos := jugador.global_position + Vector3(2.5, 0.0, 1.5)
	for i in 40:
		rival._estado_jugador.rpc_id(1, pos, 1.2, Red.CAMINANDO)
		await get_tree().physics_frame
	await _esperar(0.4)
	_comprobar(Red.fantasmas.size() == 1, "aparece el fantasma del rival")
	if Red.fantasmas.size() == 1:
		var f: Node3D = Red.fantasmas.values()[0]
		_comprobar(f.global_position.distance_to(pos) < 0.5, "el fantasma se coloca donde manda el rival (%.2f m)" % f.global_position.distance_to(pos))
		_comprobar(f.etiqueta.text == "Rival" and f.anim.current_animation == "WALK", "el fantasma lleva el nombre del rival y corre")
		await _teletransportar(jugador, jugador.global_position + Vector3(-1.5, 0.0, -1.0), -60, -12)
		await _esperar(0.3)
		await _capturar("online_fantasma")
		for i in 12: # como un cliente real: el estado se repite 20 veces por segundo
			rival._estado_jugador.rpc_id(1, pos, 1.2, Red.MUERTO)
			await get_tree().physics_frame
		await _esperar(0.2)
		_comprobar(not f.visible, "un rival «muerto» se oculta hasta que reaparece (bits %d)" % f.bits)
		for i in 12:
			rival._estado_jugador.rpc_id(1, pos, 1.2, 0)
			await get_tree().physics_frame
		await _esperar(0.2)
		_comprobar(f.visible, "y vuelve a verse cuando reaparece")
	# ---------- 6. Llegadas y resultados ----------
	rival._llegue.rpc_id(1, 42.5, 300, 1)
	await _esperar_hasta(func() -> bool: return Red.jugadores.has(rival.mi_id) and Red.jugadores[rival.mi_id].llego, 2.0)
	_comprobar(Red.jugadores[rival.mi_id].llego and int(Red.jugadores[rival.mi_id].puesto) == 1, "el servidor registra la llegada del rival en el puesto 1")
	var meta := nivel.get_node("Meta") as Area3D
	await _teletransportar(jugador, meta.global_position + Vector3(-5.0, 0.1, 0), -90, -16)
	Input.action_press("mover_adelante")
	await _esperar(1.0)
	Input.action_release("mover_adelante")
	_comprobar(meta.terminado, "el jugador local cruza la portería")
	await _esperar_hasta(func() -> bool: return nivel.has_node("MenuFinal"), 8.0)
	_comprobar(nivel.completado and nivel.has_node("MenuFinal") and Red.ultimos_resultados.size() == 2,
		"al llegar el último, el servidor manda los resultados y se muestran")
	if Red.ultimos_resultados.size() == 2:
		_comprobar(Red.ultimos_resultados[0].nombre == "Rival" and int(Red.ultimos_resultados[0].puesto) == 1
			and Red.ultimos_resultados[1].nombre == "Erick" and int(Red.ultimos_resultados[1].puesto) == 2,
			"los resultados van por orden de llegada (1.º Rival, 2.º Erick)")
	_comprobar(Red.estado == Red.Estado.LOBBY, "al terminar la carrera la sala vuelve al lobby")
	await _esperar(0.6)
	await _capturar("online_resultados")
	# ---------- 7. Volver al lobby ----------
	if nivel.has_node("MenuFinal"):
		nivel.get_node("MenuFinal").volver_al_inicio.emit()
	else:
		Red.volver_al_lobby()
	var hay_lobby := func() -> bool:
		var n := get_tree().current_scene
		return n != null and n.has_method("_abrir_lobby") and n.get("lobby") != null
	await _esperar_hasta(hay_lobby, 5.0)
	_comprobar(hay_lobby.call() and Red.en_linea(), "«Volver al lobby» vuelve al menú con el lobby abierto y sigue conectado")
	# ---------- 8. Cierre ----------
	_cerrar_cliente_prueba(rival)
	await _esperar(0.4)
	_comprobar(Red.jugadores.size() == 1, "cuando un jugador se va, el servidor lo quita de la lista")
	Red.desconectar()
	await _esperar(0.4)
	_comprobar(not Red.en_linea() and Red._servidor_local == null and Red.fantasmas.is_empty(), "al salir se cierran la conexión, la sala local y los fantasmas")


# ---------- Fichas: cada modelo en un pequeño estudio ----------

func _capturar_elementos() -> void:
	# Fuera el nivel: el estudio pasa a ser la escena actual
	var nivel := get_tree().current_scene
	get_tree().root.remove_child(nivel)
	nivel.queue_free()
	var estudio := Node3D.new()
	get_tree().root.add_child(estudio)
	get_tree().current_scene = estudio
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.74, 0.84, 0.98)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.7, 0.75, 0.88)
	e.ambient_light_energy = 0.9
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.ssao_enabled = true
	env.environment = e
	estudio.add_child(env)
	var sol := DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-50, 35, 0)
	sol.light_energy = 1.1
	sol.shadow_enabled = true
	estudio.add_child(sol)
	var suelo := MeshInstance3D.new()
	var disco := CylinderMesh.new()
	disco.top_radius = 60.0
	disco.bottom_radius = 60.0
	disco.height = 0.2
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.78, 0.84, 0.96)
	mat.roughness = 0.95
	disco.material = mat
	suelo.mesh = disco
	suelo.position.y = -0.1
	estudio.add_child(suelo)
	var camara := Camera3D.new()
	camara.fov = 45.0
	estudio.add_child(camara)
	camara.current = true
	# [nombre, escena, distancia, altura a la que mira, yaw grados, pitch grados, ajustes]
	var fichas := [
		["personaje", "res://personaje/fall_guy.tscn", 4.6, 1.0, 30, -12, "idle"],
		["villano_tomate", "res://modelos/tomate.tscn", 3.4, 0.65, 25, -14, ""],
		["villano_chile", "res://modelos/chile.tscn", 4.2, 0.9, 25, -12, "fuego"],
		["villano_limon", "res://modelos/limon.tscn", 3.2, 0.0, 30, -16, "volar"],
		["coleccionable_nacho", "res://modelos/nacho.tscn", 2.8, 0.0, 20, -8, "flotar"],
		["coleccionable_corona", "res://modelos/corona.tscn", 2.8, 0.3, 25, -22, "flotar"],
		["checkpoint", "res://escenas/checkpoint.tscn", 6.6, 1.35, 40, -4, "activar"],
		["meta", "res://modelos/porteria.tscn", 14.0, 2.8, 62, -12, ""],
		["pinchos", "res://escenas/pinchos.tscn", 5.0, 0.4, 35, -28, ""],
		["barra_giratoria", "res://escenas/barra_giratoria.tscn", 13.0, 0.9, 30, -22, ""],
		["martillo", "res://escenas/martillo.tscn", 9.5, 3.0, 55, -8, "martillo"],
		["plataforma_movil", "res://escenas/plataforma_movil.tscn", 7.5, 0.2, 35, -28, "quieta"],
		["plataforma_fragil", "res://escenas/plataforma_fragil.tscn", 6.0, 0.2, 35, -30, "subir"],
		["plataforma", "res://escenas/plataforma.tscn", 8.5, 0.4, 35, -30, "cuadros"],
		["trampolin", "res://escenas/trampolin.tscn", 5.0, 0.3, 35, -26, ""],
		["ventilador", "res://escenas/ventilador.tscn", 6.5, 1.0, 35, -22, ""],
		["cinta", "res://escenas/cinta.tscn", 10.5, 0.2, 40, -34, "subir"],
		["bumper", "res://escenas/bumper.tscn", 5.0, 1.1, 25, -10, ""],
		["puertas", "res://escenas/puertas.tscn", 20.0, 2.4, 70, -10, "puertas"],
		["disco", "res://escenas/disco.tscn", 8.0, 0.2, 35, -38, "subir"],
		["rodillo", "res://escenas/rodillo.tscn", 13.0, 1.6, -112, -14, "rodillo"],
		["hielo", "res://escenas/plataforma.tscn", 7.5, 0.4, 35, -30, "hielo"],
		["carambano", "res://escenas/carambano.tscn", 11.0, 3.2, 60, -8, ""],
		["intermitente", "res://escenas/plataforma_intermitente.tscn", 6.0, 0.2, 35, -28, "subir"],
		["lanzador", "res://escenas/lanzador.tscn", 6.0, 1.0, 140, -14, "lanzador"],
		["placa", "res://escenas/placa_caliente.tscn", 7.0, 0.3, 35, -30, "placa"],
		["llamarada", "res://escenas/llamarada.tscn", 7.5, 2.0, 30, -10, "llamarada"],
	]
	for ficha in fichas:
		var escena := load(ficha[1]) as PackedScene
		var nodo := escena.instantiate()
		estudio.add_child(nodo)
		match ficha[6]:
			"idle":
				var anim := nodo.find_child("AnimationPlayer", true, false) as AnimationPlayer
				if anim:
					anim.play("Idle")
			"fuego":
				var fuego := nodo.get_node_or_null("Fuego") as CPUParticles3D
				if fuego:
					fuego.emitting = true
				nodo.rotation.x = 0.2
			"volar":
				nodo.position.y = 1.4
				(nodo.get_node("AlaI") as Node3D).rotation.z = 0.5
				(nodo.get_node("AlaD") as Node3D).rotation.z = -0.5
				ficha[3] = 1.4
			"flotar":
				nodo.position.y = 1.0
				ficha[3] += 1.0
			"activar":
				await _esperar(0.1)
				nodo.activar(true)
			"martillo":
				nodo.set_physics_process(false)
				(nodo.get_node("Pivote") as Node3D).rotation.x = 0.5
			"quieta":
				nodo.position.y = 0.3
				await get_tree().process_frame
				nodo.process_mode = Node.PROCESS_MODE_DISABLED
			"subir":
				nodo.position.y = 0.3
			"cuadros":
				nodo.tamano = Vector3(6, 1, 6)
				nodo.patron = 1
				nodo.color = Color(1.0, 0.45, 0.7)
				nodo.position.y = 0.5
			"puertas":
				nodo.semilla = 5
			"hielo":
				nodo.tamano = Vector3(6, 1, 6)
				nodo.resbaladiza = true
				nodo.position.y = 0.5
			"lanzador":
				nodo.intervalo = 1.4
				await _esperar(1.5)
			"placa":
				nodo.position.y = 0.25
				for i in 400:
					await get_tree().physics_frame
					if nodo._caliente:
						break
			"llamarada":
				for i in 400:
					await get_tree().physics_frame
					if nodo._encendida:
						break
				await _esperar(0.35)
			"rodillo":
				nodo.largo = 6.0
				nodo.intervalo = 1.0
				nodo.position.x = -6.0 # el horno queda cerca del centro y las donas ruedan hacia la cámara
				await _esperar(2.2)
		var distancia: float = ficha[2]
		var mira := Vector3(0, ficha[3], 0)
		var yaw: float = deg_to_rad(ficha[4])
		var pitch: float = deg_to_rad(ficha[5])
		camara.global_position = mira + Vector3(sin(yaw) * cos(pitch), -sin(pitch), cos(yaw) * cos(pitch)) * distancia
		camara.look_at(mira)
		await _esperar(0.7)
		await _capturar("ficha_" + ficha[0])
		if ficha[0] == "personaje" and "icono" in OS.get_cmdline_user_args():
			await _capturar_icono(camara, e, mat)
		nodo.queue_free()
		await _esperar(0.1)
	estudio.queue_free()


# Icono del juego (res://icon.png, 1024x1024). Solo se regenera con «-- solo=fichas icono»,
# para que ejecutar las pruebas no cambie archivos versionados. Recorte cuadrado de la ficha de
# Ahuacaty con las esquinas redondeadas (como los iconos de macOS). Lo usan las
# exportaciones (export_presets.cfg) y la ventana del juego.
func _capturar_icono(camara: Camera3D, entorno: Environment, suelo: StandardMaterial3D) -> void:
	# Fondo rosa chicle (el del juego) y cámara más cerca para que Ahuacaty llene el cuadro
	var fondo_antes := entorno.background_color
	var suelo_antes := suelo.albedo_color
	var posicion_antes := camara.global_position
	var rotacion_antes := camara.global_rotation
	entorno.background_color = Color(0.99, 0.62, 0.80)
	suelo.albedo_color = Color(0.99, 0.66, 0.82)
	var mira := Vector3(0, 0.95, 0)
	var yaw := deg_to_rad(22.0)
	var pitch := deg_to_rad(-9.0)
	camara.global_position = mira + Vector3(sin(yaw) * cos(pitch), -sin(pitch), cos(yaw) * cos(pitch)) * 3.0
	camara.look_at(mira)
	await _esperar(0.4)
	await RenderingServer.frame_post_draw
	var imagen := get_viewport().get_texture().get_image()
	entorno.background_color = fondo_antes
	suelo.albedo_color = suelo_antes
	camara.global_position = posicion_antes
	camara.global_rotation = rotacion_antes
	var lado := imagen.get_height()
	var recorte := imagen.get_region(Rect2i((imagen.get_width() - lado) / 2, 0, lado, lado))
	recorte.resize(TAMANO_ICONO, TAMANO_ICONO, Image.INTERPOLATE_LANCZOS)
	recorte.convert(Image.FORMAT_RGBA8)
	var radio := TAMANO_ICONO * 0.22
	for y in TAMANO_ICONO:
		for x in TAMANO_ICONO:
			# Distancia al rectángulo interior (el que queda al restar el radio)
			var dx: float = maxf(absf(x + 0.5 - TAMANO_ICONO / 2.0) - (TAMANO_ICONO / 2.0 - radio), 0.0)
			var dy: float = maxf(absf(y + 0.5 - TAMANO_ICONO / 2.0) - (TAMANO_ICONO / 2.0 - radio), 0.0)
			var fuera := sqrt(dx * dx + dy * dy) - radio
			if fuera > -1.0:
				var pixel := recorte.get_pixel(x, y)
				pixel.a = clampf(-fuera, 0.0, 1.0)   # borde suavizado de 1 px
				recorte.set_pixel(x, y, pixel)
	var error := recorte.save_png(ProjectSettings.globalize_path("res://icon.png"))
	print("captura: icon.png %s" % ["OK" if error == OK else "ERROR %d" % error])


# ---------- utilidades ----------

# Sigue los proyectiles de un lanzador durante «frames» frames de física y devuelve
# cuántos hubo en vuelo a la vez, a qué altura (sobre la base del cañón) pasó el más
# bajo por el centro del camino (a «alcance» metros del cañón, ±1.2) y a qué
# distancia del centro dio el primer bote.
func _seguir_proyectiles(lanzador: Node3D, frames: int) -> Dictionary:
	var r := {"disparos": 0, "altura_centro": 99.0, "bote_centro": false, "z_bote": 99.0}
	var botaron := {}
	for i in frames:
		await get_tree().physics_frame
		r.disparos = maxi(r.disparos, lanzador._proyectiles.size())
		for p in lanzador._proyectiles:
			var nodo: Node3D = p[0]
			var altura: float = nodo.global_position.y - lanzador.global_position.y
			var desde_centro: float = absf(nodo.global_position.z - lanzador.global_position.z) - lanzador.alcance
			if absf(desde_centro) < 1.2:
				r.altura_centro = minf(r.altura_centro, altura)
			if p[2] == 1 and not botaron.has(nodo):   # acaba de dar el primer bote
				botaron[nodo] = true
				r.z_bote = minf(r.z_bote, absf(desde_centro))
				if absf(desde_centro) < 1.5:
					r.bote_centro = true
	return r


func _teletransportar(jugador: CharacterBody3D, posicion: Vector3, yaw: float, pitch: float = -24.0) -> void:
	jugador.global_position = posicion
	jugador.velocity = Vector3.ZERO
	jugador.sin_control = 0.0
	jugador.fijar_yaw_camara(yaw)
	jugador.pivote.rotation_degrees.x = pitch
	await get_tree().physics_frame
	await get_tree().physics_frame


# Espera a que el nivel se recargue (hasta 8 s) y a que el nuevo esté listo
func _esperar_recarga(viejo: Node) -> void:
	for i in 600:
		await get_tree().process_frame
		var actual := get_tree().current_scene
		if actual != null and actual != viejo and is_instance_valid(actual) and actual.has_node("Jugador") and actual.is_node_ready():
			break
	# Un poco más: la transición (fundido) sigue un instante y el nivel viejo se libera
	await _esperar(1.0)


func _hijo_con_senal(padre: Node, senal: String) -> Node:
	for hijo in padre.get_children():
		if hijo.has_signal(senal):
			return hijo
	return null


# Espera hasta que se cumpla la condición o pase el tiempo máximo
func _esperar_hasta(condicion: Callable, maximo: float) -> bool:
	var t := 0.0
	while t < maximo:
		if condicion.call():
			return true
		await get_tree().process_frame
		t += get_process_delta_time()
	return condicion.call()


func _esperar(segundos: float) -> void:
	await get_tree().create_timer(segundos).timeout


func _capturar(nombre: String) -> void:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var imagen := get_viewport().get_texture().get_image()
	# Todas las imágenes a ANCHO_CAPTURA de ancho: si el juego va a pantalla completa
	# (5120x2880 en un monitor 5K) se reduce con Lanczos; así pesan poco y el
	# informe sale igual en cualquier pantalla.
	if imagen.get_width() > ANCHO_CAPTURA:
		imagen.resize(ANCHO_CAPTURA, roundi(imagen.get_height() * float(ANCHO_CAPTURA) / imagen.get_width()), Image.INTERPOLATE_LANCZOS)
	var ruta := ProjectSettings.globalize_path(CARPETA + nombre + ".png")
	var error := imagen.save_png(ruta)
	print("captura: %s %s" % [nombre, "OK" if error == OK else "ERROR %d" % error])


func _comprobar(condicion: bool, descripcion: String) -> void:
	pruebas += 1
	if condicion:
		print("  ok   ", descripcion)
	else:
		print("  FALLO ", descripcion)
		fallos.append(descripcion)
