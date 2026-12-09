extends CharacterBody3D

@export var velocidad: float = 5.0

@export var aceleracion: float = 8.0

@export var sensibilidad_mouse: float = 0.003

@export var gravedad: float = 9.8

# Nodos exportados para enlazar en el Inspector

@export var pivote_camara: Node3D

@export var animation_player: AnimationPlayer

@export var personaje_modelo: Node3D

func _ready() -> void:

 # Capturar el ratón al iniciar el juego

 Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _unhandled_input(event: InputEvent) -> void:

 # Liberar o capturar el ratón con la tecla ESC

 if event.is_action_pressed("ui_cancel"):

  if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:

   Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

  else:

   Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

 # Rotar la cámara con el movimiento del ratón

 if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:

  if pivote_camara:

   pivote_camara.rotate_y(-event.relative.x * sensibilidad_mouse)

   pivote_camara.rotation.x = clamp(

	pivote_camara.rotation.x - event.relative.y * sensibilidad_mouse,

	deg_to_rad(-60),

	deg_to_rad(60)

   )

func _physics_process(delta: float) -> void:

 # 1. Aplicar la gravedad si no está en el suelo

 if not is_on_floor():

  velocity.y -= gravedad * delta

 # 2. Detección directa de las teclas WASD por código

 var input_dir := Vector2.ZERO

 if Input.is_key_pressed(KEY_W):

  input_dir.y -= 1.0

 if Input.is_key_pressed(KEY_S):

  input_dir.y += 1.0

 if Input.is_key_pressed(KEY_A):

  input_dir.x -= 1.0

 if Input.is_key_pressed(KEY_D):

  input_dir.x += 1.0

 input_dir = input_dir.normalized()

 # 3. Orientar el movimiento según hacia dónde apunta la cámara

 var direction := Vector3.ZERO

 if pivote_camara:

  var basis_camara := pivote_camara.global_transform.basis

  direction = (basis_camara.z * input_dir.y + basis_camara.x * input_dir.x)

  direction.y = 0

  direction = direction.normalized()

 if direction:

  # Mover hacia la dirección calculada

  velocity.x = move_toward(velocity.x, direction.x * velocidad, aceleracion)

  velocity.z = move_toward(velocity.z, direction.z * velocidad, aceleracion)

  

  # Reproducir la animación de caminar

  if animation_player and animation_player.current_animation != "WALK":

   animation_player.play("WALK")

   

  # Rotar el modelo suavemente hacia la dirección del movimiento

  if personaje_modelo:

   var target_rotation = atan2(direction.x, direction.z)

   personaje_modelo.rotation.y = lerp_angle(personaje_modelo.rotation.y, target_rotation, 0.15)

 else:

  # Frenar suavemente cuando no se pulsa ninguna tecla

  velocity.x = move_toward(velocity.x, 0, aceleracion)

  velocity.z = move_toward(velocity.z, 0, aceleracion)

  

  # Reproducir la animación de reposo al detenerse

  if animation_player and animation_player.current_animation != "Idle":

   animation_player.play("Idle")

 # 4. Ejecutar el movimiento físico

 move_and_slide()
