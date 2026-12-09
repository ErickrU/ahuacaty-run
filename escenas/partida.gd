extends Node
# Autoload «Partida»: el catálogo de modos de juego y niveles, y la navegación
# entre escenas (menú → nivel → menú). Los menús y los niveles no se conocen
# entre sí: todos pasan por aquí.
#
#   Partida.jugar_nivel(2)        # Carrera, nivel 3 (índice 0-4)
#   Partida.jugar_modo("fiebre")  # un minijuego
#   Partida.ir_al_menu()

const Transicion := preload("res://escenas/transicion.gd")
const NivelScript := preload("res://escenas/nivel.gd")

const MENU := "res://escenas/menu_principal.tscn"

# Los cinco niveles del modo Carrera, en orden
const NIVELES := [
	{"id": "nivel1", "numero": 1, "nombre": "La pista de guacamole", "escena": "res://escenas/nivel1.tscn",
		"color": Color(1.0, 0.45, 0.7), "descripcion": "Tomates, barras giratorias y martillos."},
	{"id": "nivel2", "numero": 2, "nombre": "La fiesta de postres", "escena": "res://escenas/nivel2.tscn",
		"color": Color(0.7, 0.55, 1.0), "descripcion": "Trampolines, bumpers, puertas y donas."},
	{"id": "nivel3", "numero": 3, "nombre": "El congelador", "escena": "res://escenas/nivel3.tscn",
		"color": Color(0.55, 0.85, 1.0), "descripcion": "Hielo bien resbaloso, picos de hielo que se te vienen encima y bolazos de nieve."},
	{"id": "nivel4", "numero": 4, "nombre": "La parrilla", "escena": "res://escenas/nivel4.tscn",
		"color": Color(1.0, 0.55, 0.3), "descripcion": "Placas calientes, llamaradas y albóndigas."},
	{"id": "nivel5", "numero": 5, "nombre": "La gran final", "escena": "res://escenas/nivel5.tscn",
		"color": Color(0.45, 0.4, 0.9), "descripcion": "De noche, con fuegos artificiales y de todo un poco."},
]

# Los modos de juego. "carrera" abre la lista de niveles; los otros son un solo nivel.
const MODOS := [
	{"id": "carrera", "nombre": "Carrera", "subtitulo": "5 niveles de parkour",
		"descripcion": "Recorre los circuitos, recoge nachos y coronas y cruza la meta.",
		"color": Color(1.0, 0.45, 0.7), "escena": ""},
	{"id": "galletas", "nombre": "El piso de galletas", "subtitulo": "Supervivencia",
		"descripcion": "Las galletas se desmoronan al pisarlas. Aguanta lo más que puedas sobre las tres capas.",
		"color": Color(0.95, 0.7, 0.35), "escena": "res://escenas/galletas.tscn"},
	{"id": "fiebre", "nombre": "Fiebre de nachos", "subtitulo": "Contrarreloj · 90 s",
		"descripcion": "Recoge todos los nachos que puedas antes de que acabe el tiempo. Cada vez hay más chiles.",
		"color": Color(1.0, 0.8, 0.25), "escena": "res://escenas/fiebre.tscn"},
	{"id": "en_linea", "nombre": "En línea", "subtitulo": "Multijugador · hasta 8",
		"descripcion": "Échate una carrera contra tus amigos en cualquiera de los 5 niveles. Entra a un servidor o crea una sala.",
		"color": Color(0.45, 0.85, 0.6), "escena": ""},
]

var modo_actual := "carrera"
var nivel_actual := 0


func nivel(indice: int) -> Dictionary:
	return NIVELES[clampi(indice, 0, NIVELES.size() - 1)]


func modo(id: String) -> Dictionary:
	for m in MODOS:
		if m.id == id:
			return m
	return MODOS[0]


func jugar_nivel(indice: int) -> void:
	modo_actual = "carrera"
	nivel_actual = clampi(indice, 0, NIVELES.size() - 1)
	_reiniciar_carrera()
	var escena: String = NIVELES[nivel_actual].escena
	Transicion.cambiar(func() -> void: get_tree().change_scene_to_file(escena))


func jugar_modo(id: String) -> void:
	modo_actual = id
	var m := modo(id)
	if m.escena == "":
		jugar_nivel(0)
		return
	Transicion.cambiar(func() -> void: get_tree().change_scene_to_file(m.escena))


func ir_al_menu() -> void:
	_reiniciar_carrera()
	NivelScript.partida_iniciada = false
	Transicion.cambiar(func() -> void: get_tree().change_scene_to_file(MENU))


# Estado del modo Carrera que vive en nivel.gd (sobrevive a los reinicios del nivel)
func _reiniciar_carrera() -> void:
	NivelScript.partida_iniciada = true
	NivelScript.muertes = 0
	NivelScript.tiempo_intentos_previos = 0.0
	NivelScript.checkpoint = {}
