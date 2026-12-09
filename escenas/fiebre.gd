extends "res://escenas/minijuego.gd"
# Fiebre de nachos: una arena redonda con nachos que van apareciendo. Hay 90
# segundos para recoger todos los que puedas; cada 20 segundos entra una oleada
# de chiles perseguidores más. Si te atrapan pierdes 5 segundos y los nachos
# que llevas en la racha. Las coronas aparecen de vez en cuando y valen 50.

const NACHO := preload("res://escenas/nacho.tscn")
const CORONA := preload("res://escenas/corona.tscn")
const VILLANO := preload("res://escenas/villano.tscn")
const Coleccionable := preload("res://escenas/coleccionable.gd")

@export var duracion: float = 90.0
@export var radio_arena: float = 13.0
@export var nachos_simultaneos: int = 8
@export var cada_oleada: float = 20.0
@export var penalizacion: float = 5.0

var restante := 0.0
var nachos := 0
var coronas := 0
var racha := 0
var mejor_racha := 0
var proxima_oleada := 0.0
var proxima_corona := 0.0
var ultimo_entero := -1
var rng := RandomNumberGenerator.new()
var invulnerable := 0.0


func _preparar() -> void:
	rng.seed = Time.get_ticks_msec()
	restante = duracion
	hud.actualizar_tiempo(restante)
	_actualizar_hud()


func _empezar() -> void:
	for i in nachos_simultaneos:
		_poner_nacho()
	proxima_oleada = cada_oleada
	proxima_corona = 12.0
	_oleada(1)


func _tic(delta: float) -> void:
	restante -= delta
	invulnerable -= delta
	hud.actualizar_tiempo(maxf(restante, 0.0))
	var entero := int(ceil(restante))
	if entero != ultimo_entero:
		ultimo_entero = entero
		if entero <= 5 and entero > 0:
			Sfx.tocar("pitido", -6.0)
			hud.mostrar_mensaje(str(entero), 0.5)
	if restante <= 0.0:
		Sfx.tocar("pitido_final", -4.0)
		terminar("¡Tiempo!", true)
		return
	proxima_oleada -= delta
	if proxima_oleada <= 0.0:
		proxima_oleada = cada_oleada
		_oleada(1 + int((duracion - restante) / cada_oleada))
	proxima_corona -= delta
	if proxima_corona <= 0.0:
		proxima_corona = rng.randf_range(14.0, 20.0)
		_poner_corona()


# ---------- coleccionables ----------

func _posicion_libre() -> Vector3:
	for intento in 20:
		var a := rng.randf() * TAU
		var d := rng.randf_range(2.0, radio_arena - 1.5)
		var p := Vector3(cos(a) * d, 0.0, sin(a) * d)
		if p.distance_to(player.global_position) > 4.0:
			return p
	return Vector3(rng.randf_range(-5, 5), 0, rng.randf_range(-5, 5))


func _poner_nacho() -> void:
	var nacho := NACHO.instantiate()
	nacho.position = _posicion_libre()
	$Coleccionables.add_child(nacho)
	# Aparece con un "pop"
	var modelo := nacho.get_node("Modelo") as Node3D
	modelo.scale = Vector3.ZERO
	nacho.create_tween().tween_property(modelo, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _poner_corona() -> void:
	var corona := CORONA.instantiate()
	corona.position = _posicion_libre()
	$Coleccionables.add_child(corona)
	var modelo := corona.get_node("Modelo") as Node3D
	modelo.scale = Vector3.ZERO
	corona.create_tween().tween_property(modelo, "scale", Vector3.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Efectos.fuente(self, corona.position + Vector3(0, 1, 0), Color(1.0, 0.85, 0.3), 16)
	hud.mostrar_aviso("¡Corona!", 1.2)
	# Si nadie la coge en 8 s, desaparece
	get_tree().create_timer(8.0).timeout.connect(func() -> void:
		if is_instance_valid(corona) and not corona.recogido:
			corona.queue_free())


func recoger_coleccionable(coleccionable: Node) -> void:
	if coleccionable.tipo == Coleccionable.Tipo.CORONA:
		coronas += 1
	else:
		nachos += 1
		racha += 1
		mejor_racha = maxi(mejor_racha, racha)
		# Racha: cada 5 nachos seguidos sin que te atrapen, +20 extra
		if racha % 5 == 0:
			score += 20
			hud.mostrar_aviso("¡Racha x%d! +20" % (racha / 5), 1.0)
			Sfx.tocar("level_up", -8.0)
		call_deferred("_poner_nacho")
	super.recoger_coleccionable(coleccionable)


# ---------- chiles ----------

func _oleada(numero: int) -> void:
	Sfx.tocar("oleada", -6.0)
	hud.mostrar_aviso("¡Oleada %d: llegan chiles!" % numero, 1.6)
	var cuantos := 1 if numero == 1 else 2
	for k in cuantos:
		var villano := VILLANO.instantiate()
		villano.tipo = 1 # PERSEGUIDOR
		villano.speed = 2.2 + 0.25 * numero
		villano.rango_persecucion = radio_arena * 2.0
		villano.factor_persecucion = 1.6
		villano.distancia = radio_arena - 3.0
		var a := rng.randf() * TAU
		# Entran desde el borde, lejos del jugador
		var p := Vector3(cos(a), 0, sin(a)) * (radio_arena - 1.5)
		if p.distance_to(player.global_position) < 6.0:
			p = -p
		villano.position = p
		villano.eje = Vector3(-sin(a), 0, cos(a))
		$Villanos.add_child(villano)
		Efectos.chispas(self, p + Vector3(0, 0.8, 0), Color(1.0, 0.4, 0.15), 16, 5.0, 1.2)


# Un chile atrapa al jugador: penalización en vez de muerte
func perder(_titulo: String) -> void:
	if terminado or invulnerable > 0.0:
		return
	invulnerable = 1.5
	restante -= penalizacion
	racha = 0
	Sfx.tocar("muerte", -8.0, 1.3)
	hud.mostrar_mensaje("¡Te atraparon!\n-%d s" % int(penalizacion), 1.0)
	player.sacudir_camara(0.3, 0.4)
	# Lo aparta de un empujón hacia el centro
	var dir := -player.global_position
	dir.y = 0.0
	if dir.length() < 0.5:
		dir = Vector3(1, 0, 0)
	player.empujar(dir.normalized() * 9.0 + Vector3.UP * 7.0, 0.4, "")


func _caida() -> void:
	# Caer de la arena cuesta tiempo y te devuelve al centro
	if terminado:
		return
	restante -= penalizacion
	racha = 0
	hud.mostrar_mensaje("¡A la baba!\n-%d s" % int(penalizacion), 1.0)
	Sfx.tocar("muerte", -8.0)
	player.global_position = Vector3(0, 1.0, 0)
	player.velocity = Vector3.ZERO


func _actualizar_hud() -> void:
	hud.puntos_label.text = "Puntos: %d   Racha: %d" % [score, racha]
	hud.coleccionables_label.text = "Nachos: %d   Coronas: %d" % [nachos, coronas]


func _resumen(record: Dictionary, nuevos: Dictionary) -> Array:
	return [
		["Puntos", str(score), str(record.get("puntos", 0)) + ("  ¡Nuevo!" if nuevos.get("puntos", false) else "")],
		["Nachos", str(nachos), ""],
		["Coronas", str(coronas), ""],
		["Mejor racha", str(mejor_racha), ""],
	]
