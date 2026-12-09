extends RefCounted
# Acciones de entrada del juego. Están definidas en Proyecto > Ajustes > Mapa
# de entrada (project.godot); aquí se vuelven a registrar por si faltara
# alguna, así el juego funciona igual aunque se borre el mapa del proyecto.
#
#   mover_adelante   W / ↑        mover_atras      S / ↓
#   mover_izquierda  A / ←        mover_derecha    D / →
#   saltar           Espacio      dash             Shift
#   pausa            Esc / P      cámara           ratón

const ACCIONES := {
	"mover_adelante": [KEY_W, KEY_UP],
	"mover_atras": [KEY_S, KEY_DOWN],
	"mover_izquierda": [KEY_A, KEY_LEFT],
	"mover_derecha": [KEY_D, KEY_RIGHT],
	"saltar": [KEY_SPACE],
	"dash": [KEY_SHIFT],
	"pausa": [KEY_ESCAPE, KEY_P],
}

static var _registradas := false


static func registrar() -> void:
	if _registradas:
		return
	_registradas = true
	for accion in ACCIONES:
		if not InputMap.has_action(accion):
			InputMap.add_action(accion)
		for tecla in ACCIONES[accion]:
			var evento := InputEventKey.new()
			evento.physical_keycode = tecla
			if not InputMap.action_has_event(accion, evento):
				InputMap.action_add_event(accion, evento)


# Texto para mostrar los controles en pantalla
static func descripcion() -> String:
	return "W A S D / flechas : moverse      Ratón : girar la cámara\nEspacio : saltar (doble salto al subir de rango)\nShift : dash      Esc / P : pausa"
