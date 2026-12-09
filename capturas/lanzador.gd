extends Node
# Arranca un script de utilidades (capturas, rendimiento) colgándolo de la raíz
# del árbol, para que sobreviva al cambio de escena hacia el nivel.

@export var script_util: Script = preload("res://capturas/capturas.gd")


func _ready() -> void:
	var util: Node = script_util.new()
	util.name = "Util"
	get_tree().root.add_child.call_deferred(util)
