extends CharacterBody3D
# Ahuacaty, el Fall Guy que controla el jugador: correr relativo a la cámara,
# saltar (coyote time, jump buffer y doble salto desbloqueable), dash, cámara
# en tercera persona con el ratón, y todo el "feedback": estirarse al saltar,
# aplastarse al aterrizar, polvo, sonidos, sacudida de cámara, empujones de
# los obstáculos y animación de muerte.
#
# El modelo (personaje/fall_guy.tscn) mira hacia +Z, por eso la rotación hacia
# donde camina se calcula con atan2(dir.x, dir.z).

const Controles := preload("res://escenas/controles.gd")
const Sfx := preload("res://escenas/sfx.gd")
const Fantasma := preload("res://escenas/fantasma.gd")
const Efectos := preload("res://escenas/efectos.gd")

@export_group("Movimiento")
@export var speed: float = 6.5
@export var aceleracion: float = 45.0        # en el suelo (unidades/s²)
@export var aceleracion_aire: float = 18.0
@export var aceleracion_hielo: float = 5.5   # sobre plataformas del grupo "hielo": patina
@export var jump_velocity: float = 8.2
@export var gravedad: float = 18.0           # mientras sube
@export var gravedad_caida: float = 24.0     # mientras baja: la caída se siente más firme
# Segundos en los que aún se puede saltar tras salir de un borde
@export var coyote_time: float = 0.12
# Segundos que se "recuerda" la tecla de salto pulsada antes de tocar el suelo
@export var jump_buffer: float = 0.12
# Saltos extra en el aire (0 = solo salto normal; el level up lo pone en 1)
@export var saltos_extra: int = 0

@export_group("Dash")
@export var dash_speed: float = 17.0
@export var dash_duration: float = 0.22
@export var dash_cooldown: float = 1.0

@export_group("Cámara")
@export var sensibilidad_mouse: float = 0.0025
@export var distancia_camara: float = 6.5
@export var pitch_inicial: float = -24.0     # grados; negativo = la cámara mira desde arriba
@export var yaw_inicial: float = -90.0       # grados; -90 = mirando hacia +X (el circuito)
@export var pitch_minimo: float = -70.0
@export var pitch_maximo: float = 20.0

@onready var modelo: Node3D = $Modelo
@onready var pivote: Node3D = $PivoteCamara
@onready var brazo: SpringArm3D = $PivoteCamara/SpringArm3D
@onready var camara: Camera3D = $PivoteCamara/SpringArm3D/Camera3D
var anim: AnimationPlayer

# Estado interno
var controlable := true
var is_dashing := false
var can_dash := true
var dash_direction := Vector3.ZERO
var sin_control := 0.0          # segundos sin obedecer al teclado (tras un empujón)
var saltos_restantes := 0
var tiempo_coyote := 0.0
var tiempo_buffer := 0.0
var estaba_en_suelo := false
var velocidad_caida := 0.0      # velocidad vertical justo antes de tocar el suelo
var direccion_vista := Vector3(1, 0, 0) # hacia dónde mira el modelo
var inclinacion := 0.0
var estiramiento_tween: Tween
# Empujes externos de un paso de física: los ponen los obstáculos (cintas,
# ventiladores, discos) justo antes de que el jugador se mueva y se consumen al moverse.
var arrastre := Vector3.ZERO  # velocidad extra horizontal (cintas, discos giratorios)
var viento := 0.0             # velocidad vertical a la que empuja un ventilador (0 = ninguno)
var en_hielo := false         # pisando una plataforma resbaladiza
var sacudida_restante := 0.0
var sacudida_duracion := 0.0
var sacudida_fuerza := 0.0


func _ready() -> void:
	Controles.registrar()
	add_to_group("jugador")
	anim = modelo.find_child("AnimationPlayer", true, false) as AnimationPlayer
	pivote.rotation_degrees = Vector3(pitch_inicial, yaw_inicial, 0)
	brazo.spring_length = distancia_camara
	brazo.add_excluded_object(get_rid()) # que la cámara no choque con el propio jugador
	# El brazo coloca la cámara en su primer paso de proceso; mientras tanto (y en
	# la pantalla de título, con el árbol en pausa) la dejamos ya detrás del jugador.
	brazo.process_mode = Node.PROCESS_MODE_ALWAYS
	camara.position = Vector3(0, 0, distancia_camara)
	direccion_vista = _adelante_camara()
	modelo.rotation.y = atan2(direccion_vista.x, direccion_vista.z)
	if anim:
		anim.play("Idle")


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and controlable:
		var sensibilidad: float = sensibilidad_mouse * Ajustes.sensibilidad
		var vertical: float = event.relative.y * sensibilidad * (-1.0 if Ajustes.invertir_camara else 1.0)
		pivote.rotate_y(-event.relative.x * sensibilidad)
		pivote.rotation.x = clampf(pivote.rotation.x - vertical, deg_to_rad(pitch_minimo), deg_to_rad(pitch_maximo))


func _process(delta: float) -> void:
	if sacudida_restante > 0.0:
		sacudida_restante = maxf(sacudida_restante - delta, 0.0)
		var fuerza := sacudida_fuerza * (sacudida_restante / sacudida_duracion)
		camara.h_offset = randf_range(-1.0, 1.0) * fuerza
		camara.v_offset = randf_range(-1.0, 1.0) * fuerza
		if sacudida_restante == 0.0:
			camara.h_offset = 0.0
			camara.v_offset = 0.0


func _physics_process(delta: float) -> void:
	var en_suelo := is_on_floor()
	if en_suelo:
		tiempo_coyote = coyote_time
		saltos_restantes = saltos_extra
	else:
		tiempo_coyote -= delta
		if viento > 0.0:
			# Dentro de la corriente de un ventilador: sube hasta la velocidad del viento
			velocity.y = move_toward(velocity.y, viento, 45.0 * delta)
		elif not is_dashing:
			velocity.y -= (gravedad if velocity.y > 0.0 else gravedad_caida) * delta
	if viento > 0.0 and en_suelo:
		velocity.y = viento * 0.6 # despega del suelo

	# Salto (con buffer: si pulsas un poco antes de aterrizar, salta al llegar)
	if Input.is_action_just_pressed("saltar"):
		tiempo_buffer = jump_buffer
	else:
		tiempo_buffer -= delta
	if tiempo_buffer > 0.0 and sin_control <= 0.0 and not is_dashing:
		if tiempo_coyote > 0.0:
			_saltar(false)
		elif saltos_restantes > 0:
			saltos_restantes -= 1
			_saltar(true)

	# Dirección deseada, relativa a hacia dónde mira la cámara
	var entrada := Input.get_vector("mover_izquierda", "mover_derecha", "mover_adelante", "mover_atras")
	var direccion := _direccion_relativa_camara(entrada)

	if is_dashing:
		velocity.x = dash_direction.x * dash_speed
		velocity.z = dash_direction.z * dash_speed
		velocity.y = 0.0 # el dash va recto, sin caer
	elif sin_control > 0.0:
		sin_control -= delta # tras un empujón se conserva el impulso
	else:
		var horizontal := Vector2(velocity.x, velocity.z)
		var objetivo := Vector2(direccion.x, direccion.z) * speed
		var acel := aceleracion if en_suelo else aceleracion_aire
		if en_suelo and en_hielo:
			acel = aceleracion_hielo # en el hielo cuesta arrancar y cuesta frenar
			if direccion == Vector3.ZERO:
				objetivo = horizontal.limit_length(speed * 1.3) # sin pulsar nada sigue deslizando
		horizontal = horizontal.move_toward(objetivo, acel * delta)
		velocity.x = horizontal.x
		velocity.z = horizontal.y

	if Input.is_action_just_pressed("dash") and can_dash and not is_dashing and sin_control <= 0.0:
		start_dash(direccion)

	velocidad_caida = velocity.y
	# El arrastre (cinta, disco) mueve al jugador sin cambiar su velocidad propia
	velocity += arrastre
	move_and_slide()
	velocity -= arrastre
	arrastre = Vector3.ZERO
	viento = 0.0

	# ¿Sobre hielo? Un rayo corto bajo los pies (al andar, move_and_slide no
	# siempre registra la colisión con el suelo porque va por floor snap)
	en_hielo = false
	if is_on_floor():
		var consulta := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 0.3, 0), global_position + Vector3(0, -0.5, 0), 1)
		consulta.exclude = [get_rid()]
		var golpe := get_world_3d().direct_space_state.intersect_ray(consulta)
		if golpe.has("collider") and golpe.collider is Node and (golpe.collider as Node).is_in_group("hielo"):
			en_hielo = true

	# Aterrizaje: solo cuenta si venía cayendo de verdad
	if is_on_floor() and not estaba_en_suelo and velocidad_caida < -5.0:
		_aterrizar(-velocidad_caida)
	estaba_en_suelo = is_on_floor()

	_animar(direccion, delta)


# ---------- Cámara ----------

# Vector unitario "hacia delante" según el giro horizontal de la cámara
func _adelante_camara() -> Vector3:
	var yaw := pivote.global_rotation.y
	return Vector3(-sin(yaw), 0.0, -cos(yaw))


func _direccion_relativa_camara(entrada: Vector2) -> Vector3:
	if entrada == Vector2.ZERO:
		return Vector3.ZERO
	var adelante := _adelante_camara()
	var derecha := Vector3(-adelante.z, 0.0, adelante.x)
	return (adelante * -entrada.y + derecha * entrada.x).normalized()


# Gira la cámara para mirar en esa dirección (al reaparecer en un checkpoint)
func fijar_yaw_camara(grados: float) -> void:
	pivote.rotation_degrees.y = grados
	direccion_vista = _adelante_camara()
	modelo.rotation.y = atan2(direccion_vista.x, direccion_vista.z)


# ---------- Movimiento ----------

func _saltar(doble: bool) -> void:
	velocity.y = jump_velocity * (0.92 if doble else 1.0)
	tiempo_buffer = 0.0
	tiempo_coyote = 0.0
	_estirar(Vector3(0.8, 1.3, 0.8), 0.2)
	Sfx.tocar("saltar", -4.0, 1.25 if doble else 1.0)
	if doble:
		Efectos.onda(get_parent(), global_position, Color(0.85, 0.95, 1.0, 0.85))


func _aterrizar(velocidad: float) -> void:
	var fuerza: float = clampf(velocidad / 20.0, 0.3, 1.0)
	_estirar(Vector3(1.0 + 0.3 * fuerza, 1.0 - 0.3 * fuerza, 1.0 + 0.3 * fuerza), 0.18)
	Efectos.polvo(get_parent(), global_position, int(6 + 8 * fuerza))
	Sfx.tocar("aterrizar", -10.0 + 6.0 * fuerza)


func start_dash(direccion: Vector3) -> void:
	is_dashing = true
	can_dash = false
	dash_direction = direccion if direccion != Vector3.ZERO else direccion_vista
	_estirar(Vector3(0.75, 0.9, 1.4), dash_duration)
	Sfx.tocar("dash", -6.0)
	Efectos.onda(get_parent(), global_position, Color(1.0, 0.9, 0.6, 0.7))
	await get_tree().create_timer(dash_duration).timeout
	is_dashing = false
	await get_tree().create_timer(dash_cooldown).timeout
	can_dash = true


# Rebote al aplastar a un villano
func rebotar() -> void:
	velocity.y = jump_velocity * 0.85
	saltos_restantes = saltos_extra
	_estirar(Vector3(0.8, 1.25, 0.8), 0.15)


# Lanzamiento hacia arriba (trampolín): como un salto grande que además
# devuelve el doble salto.
func lanzar(velocidad_y: float) -> void:
	velocity.y = velocidad_y
	saltos_restantes = saltos_extra
	tiempo_buffer = 0.0
	_estirar(Vector3(0.7, 1.45, 0.7), 0.3)


# Empujón de un obstáculo (barra giratoria, martillo, bumper): sale volando y
# durante un momento no obedece al teclado, así puede caer fuera de la plataforma.
func empujar(impulso: Vector3, duracion: float = 0.4, sonido: String = "golpe") -> void:
	velocity = impulso
	sin_control = duracion
	is_dashing = false
	sacudir_camara(0.25, 0.35)
	if sonido != "":
		Sfx.tocar(sonido, -3.0)
	# Da una voltereta en el aire
	if estiramiento_tween:
		estiramiento_tween.kill()
	modelo.scale = Vector3.ONE
	var tween := create_tween()
	tween.tween_property(modelo, "rotation:x", TAU, 0.55).set_trans(Tween.TRANS_SINE)
	tween.tween_callback(func() -> void: modelo.rotation.x = 0.0)


# Deforma el modelo y lo devuelve a su escala normal (squash & stretch)
func _estirar(factor: Vector3, duracion: float) -> void:
	if estiramiento_tween:
		estiramiento_tween.kill()
	modelo.scale = factor
	estiramiento_tween = create_tween()
	estiramiento_tween.tween_property(modelo, "scale", Vector3.ONE, duracion) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func sacudir_camara(fuerza: float = 0.3, duracion: float = 0.4) -> void:
	sacudida_fuerza = fuerza
	sacudida_duracion = duracion
	sacudida_restante = duracion


# ---------- Animación ----------

func _animar(direccion: Vector3, delta: float) -> void:
	var horizontal := Vector2(velocity.x, velocity.z)
	var rapidez := horizontal.length()
	# Gira hacia donde se mueve (o hacia donde se le empuja)
	if rapidez > 0.5:
		direccion_vista = Vector3(horizontal.x, 0.0, horizontal.y).normalized()
	var objetivo := atan2(direccion_vista.x, direccion_vista.z)
	modelo.rotation.y = lerp_angle(modelo.rotation.y, objetivo, minf(1.0, 14.0 * delta))
	# Se inclina un poco hacia delante al correr
	var objetivo_inclinacion := 0.18 * clampf(rapidez / speed, 0.0, 1.5) if is_on_floor() else 0.08
	inclinacion = lerpf(inclinacion, objetivo_inclinacion, minf(1.0, 8.0 * delta))
	if sin_control <= 0.0:
		modelo.rotation.x = inclinacion
	if anim == null:
		return
	if is_on_floor() and rapidez > 0.8 and direccion != Vector3.ZERO:
		if anim.current_animation != "WALK":
			anim.play("WALK", 0.15)
		anim.speed_scale = clampf(rapidez / speed, 0.6, 1.6) * (0.9 if en_hielo else 1.6)
	else:
		if anim.current_animation != "Idle":
			anim.play("Idle", 0.2)
		anim.speed_scale = 1.0


# ---------- Estados especiales ----------

# Color del jugador en las carreras en línea (tiñe el cuerpo del modelo)
func pintar(color: Color) -> void:
	Fantasma.pintar(modelo, color)


# ¿Está corriendo? (para que su fantasma en los demás anime WALK)
func caminando() -> bool:
	return anim != null and anim.current_animation == "WALK"


# Vuelve a obedecer al teclado tras congelar()
func descongelar() -> void:
	controlable = true
	set_physics_process(true)


# Deja al jugador quieto y sin control (menús, animaciones)
func congelar() -> void:
	controlable = false
	set_physics_process(false)
	velocity = Vector3.ZERO
	if anim:
		anim.play("Idle", 0.2)


# Animación de muerte: salta hacia arriba girando, cae y se encoge hasta
# desaparecer. Se puede esperar con: await player.morir()
func morir() -> void:
	congelar()
	sacudir_camara(0.35, 0.5)
	Sfx.tocar("muerte", -2.0)
	if estiramiento_tween:
		estiramiento_tween.kill()
	var tween := create_tween().set_parallel(true)
	tween.tween_property(modelo, "position:y", 1.6, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(modelo, "position:y", -2.5, 0.6).set_delay(0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(modelo, "rotation:y", modelo.rotation.y + TAU * 2.0, 0.9)
	tween.tween_property(modelo, "scale", Vector3(0.05, 0.05, 0.05), 0.5).set_delay(0.4)
	await tween.finished


# Celebración al llegar a la meta: saltitos girando. Se puede esperar con await.
func celebrar(duracion: float = 2.4) -> void:
	congelar()
	var tween := create_tween()
	var saltos := 3
	for i in saltos:
		tween.tween_property(modelo, "position:y", 1.0, duracion / saltos * 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.parallel().tween_property(modelo, "rotation:y", modelo.rotation.y + TAU * (i + 1), duracion / saltos * 0.5)
		tween.tween_property(modelo, "position:y", 0.0, duracion / saltos * 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tween.finished
