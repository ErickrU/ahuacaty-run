extends Node3D
# Entorno del nivel: cielo, sol, niebla, la baba y el decorado. Los colores se
# pueden cambiar por nivel desde el Inspector (o desde herramientas/nivelN.py)
# sin tocar la escena: aquí se copian los materiales y se aplican.

@export var tema: int = 0            # 0 fiesta, 1 postres, 2 hielo, 3 parrilla; lo usa decoracion.gd
@export var desde_x: float = -40.0   # zona a decorar
@export var hasta_x: float = 290.0
@export var noche: bool = false      # sol bajo y azulado, luz ambiente oscura, estrellas
@export_group("Baba")
@export var color_baba_a: Color = Color(1.0, 0.58, 0.8)
@export var color_baba_b: Color = Color(0.93, 0.3, 0.62)
@export_group("Cielo")
@export var cielo_arriba: Color = Color(0.36, 0.62, 0.98)
@export var cielo_horizonte: Color = Color(0.84, 0.92, 1.0)
@export var suelo_abajo: Color = Color(0.85, 0.45, 0.66)
@export var suelo_horizonte: Color = Color(0.97, 0.8, 0.9)
@export var color_niebla: Color = Color(0.9, 0.82, 0.94)

@onready var world_environment: WorldEnvironment = $WorldEnvironment
@onready var baba: MeshInstance3D = $Baba
@onready var decoracion: Node3D = $Decoracion


func _ready() -> void:
	# Copias propias: la escena del entorno la comparten los niveles
	var env: Environment = world_environment.environment.duplicate(true)
	world_environment.environment = env
	var cielo := env.sky.sky_material as ProceduralSkyMaterial
	if cielo:
		cielo.sky_top_color = cielo_arriba
		cielo.sky_horizon_color = cielo_horizonte
		cielo.ground_bottom_color = suelo_abajo
		cielo.ground_horizon_color = suelo_horizonte
	env.fog_light_color = color_niebla
	var material := baba.mesh.surface_get_material(0) as ShaderMaterial
	if material:
		material = material.duplicate()
		material.set_shader_parameter("color_a", color_baba_a)
		material.set_shader_parameter("color_b", color_baba_b)
		baba.set_surface_override_material(0, material)
	baba.position.x = (desde_x + hasta_x) / 2.0
	var burbujas := baba.get_node_or_null("Burbujas") as CPUParticles3D
	if burbujas:
		burbujas.color = color_baba_a.lightened(0.25)
		burbujas.emission_box_extents = Vector3((hasta_x - desde_x) / 2.0 + 20.0, 0.2, 26.0)
	if noche:
		var sol := $Sol as DirectionalLight3D
		sol.light_color = Color(0.75, 0.8, 1.0)
		sol.light_energy = 0.55
		sol.rotation_degrees = Vector3(-38, 50, 0)
		env.ambient_light_color = Color(0.45, 0.48, 0.7)
		env.ambient_light_energy = 0.9
		env.glow_intensity = 0.7
		env.glow_bloom = 0.1
		env.fog_density = 0.0016
		if cielo:
			cielo.sun_angle_max = 15.0
			cielo.sun_curve = 0.08
		_estrellas()
	if decoracion:
		decoracion.tema = tema
		decoracion.desde_x = desde_x
		decoracion.hasta_x = hasta_x
		decoracion.noche = noche


# Cielo nocturno: un puñado de estrellas que parpadean (puntos sin sombra, muy lejos)
func _estrellas() -> void:
	var p := CPUParticles3D.new()
	p.name = "Estrellas"
	p.amount = 220
	p.lifetime = 60.0
	p.preprocess = 60.0
	p.explosiveness = 0.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3((hasta_x - desde_x) / 2.0 + 150.0, 30.0, 220.0)
	p.direction = Vector3.ZERO
	p.spread = 0.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = 0.0
	p.initial_velocity_max = 0.0
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.4
	var curva := Curve.new()
	curva.add_point(Vector2(0, 0.4))
	curva.add_point(Vector2(0.5, 1.0))
	curva.add_point(Vector2(1.0, 0.4))
	p.scale_amount_curve = curva
	var esfera := SphereMesh.new()
	esfera.radius = 0.5
	esfera.height = 1.0
	esfera.radial_segments = 6
	esfera.rings = 3
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1, 1, 0.95)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.emission_enabled = true
	mat.emission = Color(1, 1, 0.9)
	mat.emission_energy_multiplier = 1.5
	esfera.material = mat
	p.mesh = esfera
	p.position = Vector3((desde_x + hasta_x) / 2.0, 95.0, 0.0)
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.emitting = true
	add_child(p)
