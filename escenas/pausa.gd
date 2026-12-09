extends CanvasLayer

# Menú de pausa (Esc o P). Main lo crea, pone el árbol en pausa y responde a
# las señales. Esc otra vez también continúa.

const Sfx := preload("res://escenas/sfx.gd")
const AJUSTES_SCENE := preload("res://escenas/ajustes_panel.tscn")

signal continuar
signal reiniciar
signal volver_al_inicio
signal salir

@onready var raiz: Control = $Raiz
@onready var panel: PanelContainer = $Raiz/Panel
@onready var boton_continuar: Button = $Raiz/Panel/Margen/Columna/BotonContinuar
@onready var boton_ajustes: Button = $Raiz/Panel/Margen/Columna/BotonAjustes
@onready var boton_reiniciar: Button = $Raiz/Panel/Margen/Columna/BotonReiniciar
@onready var boton_inicio: Button = $Raiz/Panel/Margen/Columna/BotonInicio

var ajustes: Control # panel de ajustes abierto (o null)


func _ready() -> void:
	boton_continuar.grab_focus()
	raiz.modulate.a = 0.0
	await get_tree().process_frame
	panel.pivot_offset = panel.size / 2.0
	panel.scale = Vector2(0.8, 0.8)
	var tween := create_tween().set_parallel(true).set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(raiz, "modulate:a", 1.0, 0.2)
	tween.tween_property(panel, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pausa") and ajustes == null:
		get_viewport().set_input_as_handled()
		_on_boton_continuar_pressed()


func _on_boton_continuar_pressed() -> void:
	Sfx.tocar("click", -6.0)
	continuar.emit()


func _on_boton_reiniciar_pressed() -> void:
	Sfx.tocar("click", -6.0)
	reiniciar.emit()


# Carrera en línea: no se puede reiniciar y «volver» es abandonar la carrera
func modo_en_linea() -> void:
	boton_reiniciar.visible = false
	boton_inicio.text = "Abandonar la carrera"
	$Raiz/Panel/Margen/Columna/Titulo.text = "Pausa (la carrera sigue)"


# Ajustes: se esconde el panel de pausa y se muestra el de ajustes en su lugar
func _on_boton_ajustes_pressed() -> void:
	Sfx.tocar("click", -6.0)
	panel.visible = false
	ajustes = AJUSTES_SCENE.instantiate()
	raiz.add_child(ajustes)
	ajustes.cerrar.connect(_cerrar_ajustes)


func _cerrar_ajustes() -> void:
	if ajustes != null:
		ajustes.queue_free()
		ajustes = null
	panel.visible = true
	boton_ajustes.grab_focus()


func _on_boton_inicio_pressed() -> void:
	Sfx.tocar("click", -6.0)
	volver_al_inicio.emit()


func _on_boton_salir_pressed() -> void:
	Sfx.tocar("click", -6.0)
	salir.emit()
