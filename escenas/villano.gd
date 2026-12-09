extends CharacterBody3D
# Villano: los ingredientes del guacamole que persiguen a Ahuacaty. Tres tipos
# (elige `tipo` en el Inspector; el modelo se cambia solo):
#   PATRULLA     Tomate: camina de un lado a otro sin salirse de su plataforma.
#   PERSEGUIDOR  Chile: igual, pero si el jugador está cerca y a su altura
#                corre hacia él casi al doble de velocidad (echa fuego).
#   VOLADOR      Limón alado: flota subiendo y bajando; no le importan los
#                bordes, así que puede vigilar los huecos.
# Todos mueren si el jugador les cae encima (y el jugador rebota). Si el
# jugador los toca de lado, pierde.
#
# El modelo mira hacia +Z, igual que el jugador.

const Sfx := preload("res://escenas/sfx.gd")
const Efectos := preload("res://escenas/efectos.gd")

enum Tipo { PATRULLA, PERSEGUIDOR, VOLADOR }

const MODELOS := {
	Tipo.PATRULLA: preload("res://modelos/tomate.tscn"),
	Tipo.PERSEGUIDOR: preload("res://modelos/chile.tscn"),
	Tipo.VOLADOR: preload("res://modelos/limon.tscn"),
}

@export var tipo: Tipo = Tipo.PATRULLA
@export var speed: float = 2.4
# Eje de patrulla (se normaliza) y hasta dónde se aleja de su posición inicial
@export var eje: Vector3 = Vector3(0, 0, 1)
@export var distancia: float = 4.0
@export var sentido_inicial: int = 1
@export_group("Perseguidor")
@export var rango_persecucion: float = 9.0
@export var factor_persecucion: float = 1.9
@export_group("Volador")
@export var amplitud_vuelo: float = 0.9
@export var frecuencia_vuelo: float = 0.5
@export var altura_vuelo: float = 1.4   # altura del centro sobre el punto donde se coloca

const GRAVEDAD := 22.0
const ALTURA := 1.2          # alto aproximado del modelo (para el pisotón)

@onready var zona: Area3D = $Zona
var modelo: Node3D

var origen: Vector3
var direccion: Vector3
var muerto := false
var persiguiendo := false
var tiempo := 0.0
var espera_giro := 0.0
var rayo_borde: RayCast3D
var fuego: CPUParticles3D


func _ready() -> void:
	add_to_group("villanos")
	origen = global_position
	eje.y = 0.0
	eje = eje.normalized() if eje.length() > 0.01 else Vector3(0, 0, 1)
	direccion = eje * signf(sentido_inicial if sentido_inicial != 0 else 1)
	_colocar_modelo()
	zona.body_entered.connect(_on_zona_body_entered)
	# Rayo delante de los pies que mira hacia abajo: si no toca nada, se acaba el piso
	rayo_borde = RayCast3D.new()
	rayo_borde.target_position = Vector3(0, -1.4, 0)
	rayo_borde.collision_mask = 1
	add_child(rayo_borde)
	if tipo == Tipo.VOLADOR:
		tiempo = randf() * TAU


func _colocar_modelo() -> void:
	var anterior := get_node_or_null("Modelo")
	if anterior:
		anterior.queue_free()
	modelo = MODELOS[tipo].instantiate()
	modelo.name = "Modelo"
	add_child(modelo)
	if tipo == Tipo.VOLADOR:
		# El limón flota: modelo, cuerpo físico y zona de choque suben a la altura de vuelo
		modelo.position.y = altura_vuelo
		$Forma.position.y += altura_vuelo - 0.6
		$Zona/FormaZona.position.y += altura_vuelo - 0.6
		collision_mask = 0 # flota: no choca con nada, solo su zona detecta al jugador
	fuego = modelo.get_node_or_null("Fuego") as CPUParticles3D


func _physics_process(delta: float) -> void:
	if muerto:
		return
	tiempo += delta
	espera_giro -= delta
	var velocidad := speed
	var jugador := _jugador_a_la_vista() if tipo == Tipo.PERSEGUIDOR else null
	persiguiendo = jugador != null
	if persiguiendo:
		var hacia := jugador.global_position - global_position
		hacia.y = 0.0
		if hacia.length() > 0.3:
			direccion = hacia.normalized()
		velocidad *= factor_persecucion
	if fuego:
		fuego.emitting = persiguiendo

	if tipo == Tipo.VOLADOR:
		velocity.y = 0.0
		global_position.y = origen.y + sin(tiempo * frecuencia_vuelo * TAU) * amplitud_vuelo
	elif not is_on_floor():
		velocity.y -= GRAVEDAD * delta

	# ¿Hay piso delante? (los voladores no lo miran)
	var borde := tipo != Tipo.VOLADOR and is_on_floor() and _borde_delante()
	# Límite de la patrulla: proyección del desplazamiento sobre el eje
	var avance := (global_position - origen).dot(eje)
	var limite := not persiguiendo and ( \
		(direccion.dot(eje) > 0.0 and avance >= distancia) or \
		(direccion.dot(eje) < 0.0 and avance <= -distancia))

	if persiguiendo and borde:
		velocity.x = 0.0 # persiguiendo no se tira por el borde: se queda esperando
		velocity.z = 0.0
	else:
		if (limite or borde) and espera_giro <= 0.0:
			_dar_la_vuelta()
		velocity.x = direccion.x * velocidad
		velocity.z = direccion.z * velocidad

	move_and_slide()
	# Una pared delante también lo hace girar
	if is_on_wall() and not persiguiendo and espera_giro <= 0.0:
		_dar_la_vuelta()
	_animar(delta, velocidad)


func _dar_la_vuelta() -> void:
	if persiguiendo:
		return
	direccion = -direccion
	espera_giro = 0.4
	if direccion.length() < 0.01:
		direccion = eje


func _borde_delante() -> bool:
	rayo_borde.position = direccion * 0.7 + Vector3(0, 0.3, 0)
	rayo_borde.force_raycast_update()
	return not rayo_borde.is_colliding()


func _jugador_a_la_vista() -> Node3D:
	var jugador := get_tree().get_first_node_in_group("jugador") as Node3D
	if jugador == null or not jugador.is_physics_processing():
		return null
	var diferencia := jugador.global_position - global_position
	if absf(diferencia.y) > 2.5:
		return null
	diferencia.y = 0.0
	if diferencia.length() > rango_persecucion:
		return null
	return jugador


func _animar(delta: float, velocidad: float) -> void:
	if modelo == null:
		return
	# Mira hacia donde camina
	var objetivo := atan2(direccion.x, direccion.z)
	modelo.rotation.y = lerp_angle(modelo.rotation.y, objetivo, minf(1.0, 10.0 * delta))
	match tipo:
		Tipo.VOLADOR:
			# Aletea: las alas se llaman AlaI y AlaD en el modelo
			var ala_i := modelo.get_node_or_null("AlaI") as Node3D
			var ala_d := modelo.get_node_or_null("AlaD") as Node3D
			var aleteo := sin(tiempo * 18.0) * 0.6
			if ala_i:
				ala_i.rotation.z = 0.3 + aleteo
			if ala_d:
				ala_d.rotation.z = -0.3 - aleteo
			modelo.rotation.x = 0.15
		_:
			# Saltitos al caminar, y se agita más si persigue
			var paso := absf(sin(tiempo * (14.0 if persiguiendo else 9.0)))
			modelo.position.y = paso * (0.14 if persiguiendo else 0.08)
			modelo.rotation.z = sin(tiempo * (14.0 if persiguiendo else 9.0)) * 0.08
			modelo.rotation.x = 0.2 if persiguiendo else 0.05


# Choque con el jugador: desde arriba muere el villano, de lado pierde el jugador
func _on_zona_body_entered(body: Node3D) -> void:
	if muerto or not body.is_in_group("jugador"):
		return
	var jugador := body as CharacterBody3D
	# Cayendo de verdad y con los pies claramente por encima del centro del villano
	var base_y := global_position.y + (altura_vuelo - 0.6 if tipo == Tipo.VOLADOR else 0.0)
	var desde_arriba: bool = jugador.velocity.y < -1.0 and jugador.global_position.y > base_y + ALTURA * 0.5
	if desde_arriba:
		morir(jugador)
		return
	var nivel := get_tree().current_scene
	if nivel != null and nivel.has_method("perder"):
		nivel.perder("¡Te atraparon!")
	else:
		get_tree().reload_current_scene()


func morir(jugador: CharacterBody3D) -> void:
	muerto = true
	zona.set_deferred("monitoring", false)
	collision_layer = 0
	collision_mask = 0
	if jugador.has_method("rebotar"):
		jugador.rebotar()
	Sfx.tocar("pisoton", -3.0)
	Sfx.tocar("rebote", -8.0, 1.1)
	var nivel := get_tree().current_scene
	if nivel != null and nivel.has_method("enemigo_eliminado"):
		nivel.enemigo_eliminado(self)
	Efectos.chispas(get_parent(), global_position + Vector3(0, 0.6, 0), _color_chispas(), 18, 5.0, 1.3)
	if fuego:
		fuego.emitting = false
	# Se aplasta y desaparece
	var tween := create_tween().set_parallel(true)
	tween.tween_property(modelo, "scale", Vector3(1.6, 0.15, 1.6), 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(modelo, "position:y", modelo.position.y - 0.1, 0.25)
	tween.chain().tween_property(modelo, "scale", Vector3.ZERO, 0.2).set_delay(0.3)
	tween.chain().tween_callback(queue_free)


func _color_chispas() -> Color:
	match tipo:
		Tipo.PERSEGUIDOR:
			return Color(1.0, 0.35, 0.15)
		Tipo.VOLADOR:
			return Color(0.85, 0.95, 0.35)
		_:
			return Color(0.95, 0.25, 0.2)
