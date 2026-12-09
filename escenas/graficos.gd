extends Node
# Autoload «Graficos»: ajusta la resolución del render 3D al tamaño real de la
# ventana. En pantallas 4K/5K a pantalla completa el 3D se dibuja a como mucho
# ALTURA_MAXIMA píxeles de alto y se reescala (bilineal: FSR cuesta unos 2,5 ms
# a 5K en este equipo); la interfaz (HUD, menús) sigue a resolución nativa, así
# que el texto queda nítido.
#
# Medido en un M5 con monitor 5K (5120x2880): de 43 fps a más de 100.

const ALTURA_MAXIMA := 1440.0
const ESCALA_MINIMA := 0.33 # calidad «Baja» en 5K: 1080p

var altura_maxima := ALTURA_MAXIMA # la cambia Ajustes (calidad gráfica)


func _ready() -> void:
	get_tree().root.size_changed.connect(_ajustar)
	_ajustar()


# Calidad gráfica desde Ajustes: altura máxima del render 3D en píxeles.
func limitar_altura(pixeles: float) -> void:
	altura_maxima = maxf(240.0, pixeles)
	_ajustar()


func _ajustar() -> void:
	var raiz := get_tree().root
	var alto := float(raiz.size.y) # píxeles reales (ya con el factor hidpi)
	if alto <= 0.0:
		return
	var escala := clampf(altura_maxima / alto, ESCALA_MINIMA, 1.0)
	raiz.scaling_3d_scale = escala
	raiz.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
