#!/bin/zsh
# Construye el informe en PDF ("Ahuacaty Run.pdf") a partir de docs/informe.html.
#
#   herramientas/informe.sh            # usa las capturas que ya hay en docs/img
#   herramientas/informe.sh --capturas # primero regenera las capturas con Godot
#
# Pasos: (1) opcionalmente lanza Godot con capturas/capturas.tscn, que guarda
# docs/img/*.png y ejecuta las pruebas automáticas; (2) convierte las capturas a
# JPG y monta las filas del mapa con ImageMagick; (3) imprime el HTML a PDF con
# Google Chrome en modo headless. El PDF queda en docs/. Si hay matrícula
# (variable MATRICULA o archivo .matricula, que no se versiona) se genera además
# la copia del curso, con la matrícula, en la carpeta de arriba.
set -euo pipefail
cd "$(dirname "$0")/.."
RAIZ="$(pwd)"
NOMBRE="Ahuacaty Run"
# Chrome / Chromium: la variable CHROME, la app de macOS o lo que haya en el PATH
if [[ -z "${CHROME:-}" ]]; then
  for candidato in "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" "/Applications/Chromium.app/Contents/MacOS/Chromium" \
    "$(command -v google-chrome 2>/dev/null || true)" "$(command -v chromium 2>/dev/null || true)" "$(command -v chromium-browser 2>/dev/null || true)"; do
    if [[ -n "$candidato" && -x "$candidato" ]]; then CHROME="$candidato"; break; fi
  done
fi
[[ -n "${CHROME:-}" ]] || { echo "No encuentro Google Chrome ni Chromium: pon CHROME=/ruta/al/ejecutable"; exit 1; }
command -v magick > /dev/null || { echo "Falta ImageMagick 7 (magick): brew install imagemagick"; exit 1; }
# Matrícula del autor: solo aparece en la copia del curso, nunca en el repositorio.
# Se toma de la variable MATRICULA o del archivo .matricula (está en .gitignore).
MATRICULA="${MATRICULA:-$(cat "$RAIZ/.matricula" 2>/dev/null || true)}"

if [[ "${1:-}" == "--capturas" ]]; then
  source herramientas/godot.sh
  echo "== Capturas y pruebas (Godot) =="
  "$GODOT" --headless --path . --import > /dev/null 2>&1 || true
  "$GODOT" --path . res://capturas/capturas.tscn 2>&1 | grep -v '^\[' | grep -E 'ok|FALLO|PRUEBAS|ERROR|captura' || true
fi

echo "== Imágenes =="
# capturas.gd ya guarda todo a 1600 px de ancho; el «-resize» es por si quedan
# imágenes antiguas más grandes, para que los recortes sean siempre iguales.
cd docs/img
for f in *.png(N); do   # (N): sin PNG (clon recién hecho, solo trae los JPG) no hay nada que convertir
  [[ "$f" == mapa*_fila* ]] && continue
  if [[ "$f" == ficha_* ]]; then
    # Fichas: recorte centrado (el modelo queda más grande en la tarjeta)
    magick "$f" -resize '1600x900>' -gravity center -crop 64%x74%+0+24 +repage -quality 88 "${f%.png}.jpg"
  else
    magick "$f" -resize '1600x900>' -quality 86 "${f%.png}.jpg"
  fi
done
# Mapas de los cinco niveles: franja del circuito en la vista isométrica y filas
# del mapa cenital (tramos 1-2 y 3-4 pegados)
for m in mapa mapa2 mapa3 mapa4 mapa5; do
  [[ -f "${m}_isometrico.png" ]] || continue
  magick "${m}_isometrico.png" -resize '1600x900>' -crop 1600x330+0+290 +repage -quality 88 "${m}_isometrico.jpg"
  magick "${m}_tramo1.png" "${m}_tramo2.png" -resize '1600x900>' +append -quality 88 "${m}_fila1.jpg"
  magick "${m}_tramo3.png" "${m}_tramo4.png" -resize '1600x900>' +append -quality 88 "${m}_fila2.jpg"
done
cd "$RAIZ"

echo "== PDF =="
imprimir() {   # imprimir <html> <pdf>
  "$CHROME" --headless=new --disable-gpu --no-pdf-header-footer \
    --run-all-compositor-stages-before-draw --virtual-time-budget=8000 \
    --print-to-pdf="$2" "file://$1" 2>/dev/null
}
# Copia pública (la del repositorio): sin matrícula
imprimir "$RAIZ/docs/informe.html" "$RAIZ/docs/$NOMBRE.pdf"
ls -la "$RAIZ/docs/$NOMBRE.pdf"
# Copia del curso: con la matrícula, en la carpeta de arriba (fuera del repositorio)
if [[ -n "$MATRICULA" ]]; then
  sed "s|<!--MATRICULA-->|<div><span>Matrícula:</span> $MATRICULA</div>|" docs/informe.html > docs/.informe_curso.html
  imprimir "$RAIZ/docs/.informe_curso.html" "$RAIZ/../$NOMBRE.pdf"
  rm -f docs/.informe_curso.html
  ls -la "$RAIZ/../$NOMBRE.pdf"
fi
