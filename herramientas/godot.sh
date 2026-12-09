# Localiza el ejecutable de Godot 4.7 y lo deja en $GODOT. Lo cargan informe.sh y
# exportar.sh con «source». Orden: la variable GODOT, «godot» en el PATH y las
# instalaciones habituales (Steam y /Applications en macOS, Steam en Linux).
if [[ -z "${GODOT:-}" ]]; then
  for candidato in "$(command -v godot 2>/dev/null || true)" "$(command -v godot4 2>/dev/null || true)" \
    "$HOME/Library/Application Support/Steam/steamapps/common/Godot Engine/Godot.app/Contents/MacOS/Godot" \
    "/Applications/Godot.app/Contents/MacOS/Godot" \
    "$HOME/.local/share/Steam/steamapps/common/Godot Engine/godot.x11.opt.tools.64"; do
    if [[ -n "$candidato" && -x "$candidato" ]]; then GODOT="$candidato"; break; fi
  done
fi
if [[ -z "${GODOT:-}" ]]; then
  echo "No encuentro Godot. Instálalo (https://godotengine.org/download) o indica dónde está:" >&2
  echo "  GODOT=/ruta/al/ejecutable herramientas/exportar.sh   (o informe.sh)" >&2
  exit 1
fi
