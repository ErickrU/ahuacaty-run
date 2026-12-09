extends Node3D
# Martillo pendular: cuelga de un marco y barre el camino de lado a lado. Si
# golpea al jugador lo manda volando en la dirección del golpe (puede caer de
# la plataforma). Colócalo con los pies del marco sobre el suelo; el camino
# pasa entre los dos postes.
#
# En el Inspector:
#   amplitud_grados  cuánto se abre el péndulo hacia cada lado
#   periodo          segundos de un vaivén completo
#   fase             desfase inicial (en grados) para que varios no vayan al unísono
#   fuerza           empujón horizontal; fuerza_vertical, el salto que da el golpe

@export var amplitud_grados: float = 70.0
@export var periodo: float = 2.4
@export var fase: float = 0.0
@export var fuerza: float = 13.0
@export var fuerza_vertical: float = 7.0

@onready var pivote: Node3D = $Pivote
@onready var cabeza: Node3D = $Pivote/Cabeza
@onready var golpe: Area3D = $Pivote/Golpe

var tiempo := 0.0
var velocidad_angular := 0.0 # rad/s alrededor de X


func _ready() -> void:
	tiempo = deg_to_rad(fase) / (TAU / periodo)
	golpe.body_entered.connect(_on_golpe_body_entered)


func _physics_process(delta: float) -> void:
	tiempo += delta
	var omega := TAU / periodo
	var amplitud := deg_to_rad(amplitud_grados)
	pivote.rotation.x = amplitud * sin(tiempo * omega)
	velocidad_angular = amplitud * omega * cos(tiempo * omega)


func _on_golpe_body_entered(body: Node3D) -> void:
	if not body.is_in_group("jugador") or not body.has_method("empujar"):
		return
	# Velocidad de la cabeza del martillo: v = ω × r (ω va sobre el eje X del marco)
	var r := cabeza.global_position - pivote.global_position
	var omega := global_transform.basis.x.normalized() * velocidad_angular
	var v := omega.cross(r)
	v.y = 0.0
	if v.length() < 1.0:
		# Casi parado en un extremo: aparta al jugador de la cabeza
		v = body.global_position - cabeza.global_position
		v.y = 0.0
	if v.length() < 0.01:
		v = Vector3(0, 0, 1)
	body.empujar(v.normalized() * fuerza + Vector3.UP * fuerza_vertical)
