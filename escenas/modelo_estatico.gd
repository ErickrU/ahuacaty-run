extends Node3D
# Raíz de un modelo compuesto por varias MeshInstance3D (tomate, nacho, corona,
# portería...). Al entrar en escena junta todas sus mallas en una sola, con una
# superficie por material, para que el modelo cueste un objeto en vez de doce.
# La malla combinada se comparte entre todas las copias del mismo modelo.
#
#   excluir  nombres de nodos que no se deben combinar porque se animan por
#            separado (las alas del limón, la tela de la bandera...)

const Mallas := preload("res://escenas/mallas.gd")

@export var excluir: Array[String] = []
@export var combinar: bool = true


func _ready() -> void:
	if Engine.is_editor_hint() or not combinar:
		return
	Mallas.combinar(self, scene_file_path if scene_file_path != "" else name, excluir)
