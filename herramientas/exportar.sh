#!/bin/zsh
# Exporta Ahuacaty Run listo para descargar (macOS, Windows, Linux) y el servidor
# dedicado para AWS, con los presets de export_presets.cfg. Todo queda en
# exportado/ (carpeta con .gdignore, Godot no la toca).
#
#   herramientas/exportar.sh                 # todas las plataformas
#   herramientas/exportar.sh mac win linux   # solo las indicadas
#   herramientas/exportar.sh servidor        # solo el servidor (arm64 + x86_64)
#
# Firma de macOS: sin certificado, Godot firma «ad hoc» (sirve en la Mac propia;
# en otras hay que autorizarlo una vez en Ajustes del Sistema → Privacidad y
# seguridad → «Abrir de todos modos»). Con un certificado «Developer ID
# Application» de Apple:
#   IDENTIDAD="Developer ID Application: Nombre (EQUIPO)" herramientas/exportar.sh mac
# y para notarizar (sin aviso de Gatekeeper) además:
#   NOTARIZAR=1 GODOT_MACOS_NOTARIZATION_APPLE_ID_NAME=correo@ejemplo.com \
#   GODOT_MACOS_NOTARIZATION_APPLE_ID_PASSWORD=contraseña-de-app herramientas/exportar.sh mac
# (contraseña «para apps» de appleid.apple.com, con 2FA activado). Godot sube el
# DMG a Apple y espera el veredicto; después se graba el ticket con stapler.
set -euo pipefail
cd "$(dirname "$0")/.."
RAIZ="$(pwd)"
NOMBRE="Ahuacaty Run"
source herramientas/godot.sh
IDENTIDAD="${IDENTIDAD:-}"
NOTARIZAR="${NOTARIZAR:-0}"
SALIDA="$RAIZ/exportado"
VERSION="$(grep -E '^config/version=' project.godot | sed -E 's/.*="(.*)"/\1/')"
VERSION="${VERSION:-0.0}"

PLATAFORMAS=("$@")
(( ${#PLATAFORMAS[@]} )) || PLATAFORMAS=(mac win linux servidor)

mkdir -p "$SALIDA"
touch "$SALIDA/.gdignore"
# Clon recién hecho: importar los recursos antes de exportar (crea .godot/)
if [[ ! -d .godot/imported ]]; then
  echo "== Primera importación de recursos"
  "$GODOT" --headless --path . --import > /dev/null 2>&1 || true
  "$GODOT" --headless --path . --import > /dev/null 2>&1 || true   # la 2.ª pasada ya carga el tema con la fuente importada
fi
PRESETS="$RAIZ/export_presets.cfg"
cp "$PRESETS" "$SALIDA/.export_presets.antes"
restaurar() { cp "$SALIDA/.export_presets.antes" "$PRESETS"; rm -f "$SALIDA/.export_presets.antes"; }
trap restaurar EXIT

# Identidad de firma y notarización (solo preset macOS). Si no se pide nada se
# deja lo que hay en el archivo: identidad vacía = firma ad hoc.
if [[ -n "$IDENTIDAD" ]]; then
  sed -i '' "s|^codesign/identity=.*|codesign/identity=\"$IDENTIDAD\"|" "$PRESETS"
fi
if [[ "$NOTARIZAR" == "1" ]]; then
  [[ -n "$IDENTIDAD" ]] || { echo "NOTARIZAR=1 necesita IDENTIDAD (Apple solo notariza apps firmadas con Developer ID)"; exit 1; }
  sed -i '' 's|^notarization/notarization=.*|notarization/notarization=2|' "$PRESETS"
fi

exportar() {   # exportar <preset> <ruta de salida>
  echo "== $1 → $2"
  mkdir -p "$(dirname "$2")"
  local log="$SALIDA/.export.log"
  if ! "$GODOT" --headless --path . --export-release "$1" "$2" > "$log" 2>&1; then
    grep -v '^\[' "$log" | tail -20
    echo "ERROR exportando «$1»"; exit 1
  fi
  # Godot avisa pero no falla con algunas cosas (plantillas, rcedit...): mostrarlas
  grep -iE "error|warning|advert" "$log" | grep -v "^\[" | grep -v "Notarization: not enabled\|codesign/identity\|rcedit" || true
}

for p in "${PLATAFORMAS[@]}"; do
  case "$p" in
    mac)
      exportar "macOS" "$SALIDA/$NOMBRE.dmg"
      if [[ "$NOTARIZAR" == "1" ]]; then
        echo "== Grabando el ticket de notarización en el DMG"
        xcrun stapler staple "$SALIDA/$NOMBRE.dmg"
      fi
      ;;
    win)
      rm -rf "$SALIDA/windows"
      exportar "Windows" "$SALIDA/windows/$NOMBRE.exe"
      (cd "$SALIDA" && rm -f "$NOMBRE - Windows.zip" && zip -qr "$NOMBRE - Windows.zip" windows -x '.*')
      ;;
    linux)
      rm -rf "$SALIDA/linux"
      exportar "Linux" "$SALIDA/linux/ahuacaty-run.x86_64"
      (cd "$SALIDA" && rm -f "$NOMBRE - Linux.zip" && zip -qr "$NOMBRE - Linux.zip" linux -x '.*')
      ;;
    servidor)
      rm -rf "$SALIDA/servidor"
      exportar "Servidor Linux arm64" "$SALIDA/servidor/ahuacaty-servidor.arm64"
      exportar "Servidor Linux x86_64" "$SALIDA/servidor/ahuacaty-servidor.x86_64"
      cp "$RAIZ/aws/ahuacaty-servidor.service" "$SALIDA/servidor/"
      (cd "$SALIDA" && rm -f ahuacaty-servidor.zip && zip -qr ahuacaty-servidor.zip servidor -x '.*')
      ;;
    *) echo "Plataforma desconocida: $p (mac, win, linux, servidor)"; exit 1 ;;
  esac
done

echo "== Resultado (versión $VERSION)"
# (N): si solo se exportó una plataforma no hay .dmg o .zip de las demás
(cd "$SALIDA" && shasum -a 256 *.dmg(N) *.zip(N) | tee SHA256SUMS.txt)
du -sh "$SALIDA"/*.dmg(N) "$SALIDA"/*.zip(N)
