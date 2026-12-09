extends Node
# Mide el rendimiento del nivel desde la terminal:
#   godot --path . --resolution 1280x720 res://capturas/rendimiento.tscn -- [opciones]
# Opciones: sin-ssao, sin-glow, sin-sombras, sombras-2, escala=0.75, nivel=2
# Imprime FPS medios, tiempo por frame, draw calls, objetos y primitivas en
# varios puntos del circuito, con el vsync desactivado.

const NivelScript := preload("res://escenas/nivel.gd")

var puntos := [
	["salida", Vector3(4.5, 2.6, 9.5), Vector3(14, 1.5, 0)],
	["tomates", Vector3(40, 5.0, 8.0), Vector3(55, 2.5, 0)],
	["martillos", Vector3(124, 9.5, 8.0), Vector3(140, 6.5, 0)],
	["chiles", Vector3(154, 9.5, -10.0), Vector3(170, 6.5, 0)],
	["meta", Vector3(236, 15.5, 7.0), Vector3(247, 13, 0)],
]


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var nivel_num := 1
	for a in args:
		if a.begins_with("nivel="):
			nivel_num = int(a.trim_prefix("nivel="))
		if a.begins_with("escala="):
			get_tree().root.scaling_3d_scale = float(a.trim_prefix("escala="))
		if a == "fsr":
			get_tree().root.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR
		if a == "bilineal":
			get_tree().root.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
		if a == "fsr2":
			get_tree().root.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	NivelScript.partida_iniciada = true
	NivelScript.checkpoint = {}
	get_tree().change_scene_to_file("res://escenas/nivel%d.tscn" % nivel_num)
	await get_tree().create_timer(0.8).timeout
	var nivel := get_tree().current_scene
	var env := (nivel.get_node("Entorno/WorldEnvironment") as WorldEnvironment).environment
	var sol := nivel.get_node("Entorno/Sol") as DirectionalLight3D
	if "sin-ssao" in args:
		env.ssao_enabled = false
	if "sin-glow" in args:
		env.glow_enabled = false
	if "sin-sombras" in args:
		sol.shadow_enabled = false
	if "sombras-2" in args:
		sol.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	if "sombras-2048" in args:
		RenderingServer.directional_shadow_atlas_set_size(2048, true)
	if "sombras-duras" in args:
		RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_HARD)
	if "sin-decoracion" in args:
		nivel.get_node("Entorno/Decoracion").visible = false
		nivel.get_node("Entorno/Decoracion").set_process(false)
	if "sin-baba" in args:
		nivel.get_node("Entorno/Baba").visible = false
	if "sin-burbujas" in args:
		nivel.get_node("Entorno/Baba/Burbujas").emitting = false
		nivel.get_node("Entorno/Baba/Burbujas").visible = false
	nivel.hud.visible = false
	var camara := Camera3D.new()
	camara.fov = 70
	nivel.add_child(camara)
	camara.current = true
	var tam := Vector2(get_tree().root.size) # píxeles reales (no el lienzo estirado de 1920x1080)
	var escala := get_tree().root.scaling_3d_scale
	print("Ventana: %s  hidpi: %s  escala3D: %.2f  -> render 3D %dx%d" % [str(DisplayServer.window_get_size()), str(DisplayServer.screen_get_scale()), escala, int(tam.x * escala), int(tam.y * escala)])
	print("Opciones: ", args)
	var total := 0.0
	for p in puntos:
		camara.global_position = p[1]
		camara.look_at(p[2])
		await get_tree().create_timer(0.6).timeout
		var frames := 0
		var inicio := Time.get_ticks_usec()
		while Time.get_ticks_usec() - inicio < 2_000_000:
			await get_tree().process_frame
			frames += 1
		var segundos := (Time.get_ticks_usec() - inicio) / 1_000_000.0
		var fps := frames / segundos
		total += fps
		var rs := RenderingServer
		print("  %-10s %6.1f fps  %5.2f ms   draw calls %5d  objetos %5d  primitivas %7d" % [p[0], fps, 1000.0 / fps,
			rs.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			rs.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME),
			rs.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
	print("  MEDIA      %6.1f fps   VRAM %.0f MB" % [total / puntos.size(), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576.0])
	get_tree().quit()
