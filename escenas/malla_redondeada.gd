@tool
extends MeshInstance3D
# MeshInstance3D que construye su propia malla redondeada (ver mallas.gd) a
# partir de unos pocos parámetros. Así los modelos generados en Python
# (herramientas/modelos.py) pueden usar cajas, cilindros y conos con bordes
# suaves, triángulos con bisel, estrellas y corazones.
#
#   tipo       CAJA: tamano = medidas; radio = redondeo de las aristas
#              CILINDRO: tamano.x = radio, tamano.y = alto; radio = redondeo de los bordes
#              CONO: tamano.x = radio base, tamano.y = alto; radio = redondeo de la punta
#              TRIANGULO: tamano = (ancho, alto, grosor); radio = redondeo de esquinas
#              ESTRELLA: tamano = (radio exterior, radio interior, grosor)
#              CORAZON: tamano = (ancho, -, grosor)
#   material   material de la superficie (se aplica como override, la malla se comparte)

const Mallas := preload("res://escenas/mallas.gd")

enum Tipo { CAJA, CILINDRO, CONO, TRIANGULO, ESTRELLA, CORAZON }

@export var tipo: Tipo = Tipo.CAJA:
	set(v):
		tipo = v
		_reconstruir()
@export var tamano: Vector3 = Vector3(1, 1, 1):
	set(v):
		tamano = v
		_reconstruir()
@export var radio: float = 0.2:
	set(v):
		radio = v
		_reconstruir()
@export var material: Material:
	set(v):
		material = v
		_reconstruir()


func _ready() -> void:
	_reconstruir()


func _reconstruir() -> void:
	if not is_inside_tree():
		return
	var m: Mesh
	match tipo:
		Tipo.CAJA:
			m = Mallas.caja_redondeada(tamano, radio)
		Tipo.CILINDRO:
			m = Mallas.cilindro_redondeado(tamano.x, tamano.y, radio)
		Tipo.CONO:
			m = Mallas.cono_redondeado(tamano.x, tamano.y, radio)
		Tipo.TRIANGULO:
			m = Mallas.extrusion(Mallas.contorno_triangulo(tamano.x, tamano.y, radio), tamano.z, minf(tamano.z * 0.45, radio * 0.6),
				4, "tri|%s|%.3f" % [tamano, radio])
		Tipo.ESTRELLA:
			m = Mallas.extrusion(Mallas.contorno_estrella(tamano.x, tamano.y, 5, radio), tamano.z, tamano.z * 0.35,
				4, "estrella|%s|%.3f" % [tamano, radio])
		Tipo.CORAZON:
			m = Mallas.extrusion(Mallas.contorno_corazon(tamano.x), tamano.z, tamano.z * 0.35,
				4, "corazon|%s" % tamano)
	mesh = m
	if material:
		set_surface_override_material(0, material)
