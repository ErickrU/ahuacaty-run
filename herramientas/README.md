# Herramientas

Godot ignora esta carpeta (`.gdignore`). Se ejecutan desde la raíz del proyecto.
Los `.py` solo necesitan Python 3.8+; los `.sh` son `zsh`, probados en macOS, y
localizan Godot con `godot.sh` (variable `GODOT`, `godot` en el `PATH` o las
instalaciones habituales).

- `python3 herramientas/modelos.py` regenera los modelos 3D de `modelos/`
  (tomate, chile, limón, nacho, corona, bandera, portería) y las escenas de las
  entidades de `escenas/` (nacho, corona, villano, checkpoint, meta, martillo y
  las escenas base de barra, pinchos, plataformas móvil/frágil/intermitente,
  trampolín, ventilador, cinta, bumper, puertas, disco, rodillo, carámbano,
  lanzador, placa caliente y llamarada). Usa `tscn.py`, un pequeño constructor
  de archivos `.tscn`; las piezas redondeadas las construye el juego con
  `escenas/malla_redondeada.gd`.
- `python3 herramientas/nivel1.py` … `nivel5.py` regeneran `escenas/nivel1.tscn`
  … `nivel5.tscn` con todo el circuito e imprimen un resumen (nachos, coronas,
  villanos, trampas, puntos máximos). Las piezas comunes están en
  `nivel_base.py` (clase `Nivel`: `plat`, `nacho`, `corona`, `villano`,
  `checkpoint`, `pinchos`, `barra`, `martillo`, `movil`, `fragil`, `trampolin`,
  `ventilador`, `cinta`, `bumper`, `puertas`, `disco`, `rodillo`, `carambano`,
  `intermitente`, `lanzador`, `placa`, `llamarada`, `fuegos`, `meta`,
  `entorno`).
- `python3 herramientas/sonidos.py` regenera `sonidos/*.wav` (33 efectos, 16-bit
  mono, sin dependencias).
- Música: las pistas `sonidos/musica_*.ogg` son de Kevin MacLeod
  (incompetech.com, CC BY 4.0; ver `sonidos/CREDITOS.txt`). Se descargaron en
  MP3 y se convirtieron a OGG Vorbis normalizados con `soundfile`
  (escribiendo por bloques de 1 s). Para cambiar una pista basta sustituir el
  archivo con el mismo nombre (`sfx.gd` acepta `.ogg`, `.mp3` o `.wav`) y
  anotar el crédito.
- `herramientas/informe.sh [--capturas]` construye `docs/Ahuacaty Run.pdf`. Con
  `MATRICULA=...` (o un archivo `.matricula` en la raíz, ignorado por git) genera
  además la copia del curso, con la matrícula, en la carpeta de arriba; la
  matrícula nunca queda en el repositorio. Con `--capturas` lanza antes Godot con
  `capturas/capturas.tscn`, que saca las imágenes a `docs/img/` (siempre a
  1600 px de ancho, aunque el juego vaya a pantalla completa) y ejecuta las 117
  comprobaciones automáticas del menú, los ajustes, los niveles, los minijuegos
  y el multijugador (servidor y dos clientes en el mismo proceso, puerto 7799
  de loopback). Necesita ImageMagick (`magick`) y Google Chrome. Para repetir
  solo una parte: `godot --path . res://capturas/capturas.tscn -- solo=nivel4,fichas`
  (secciones: `menu`, `nivel1` … `nivel5`, `galletas`, `fiebre`, `en_linea`,
  `fichas`). Con `-- solo=fichas icono` regenera además `icon.png` (1024×1024,
  esquinas redondeadas) a partir de la ficha de Ahuacaty.
- `godot --headless --path . res://capturas/probar_servidor.tscn -- servidor=IP:7777 clave=...`
  comprueba un servidor dedicado real: entra, verifica que queda registrado y
  que una clave equivocada se rechaza. Sale con código 0 si todo va bien.
- Rendimiento: `godot --path . res://capturas/rendimiento.tscn -- [opciones]`
  imprime fps, draw calls, objetos y VRAM en cinco puntos del circuito con el
  vsync apagado. Opciones: `nivel=3`, `sin-glow`, `sin-sombras`, `sombras-duras`,
  `escala=0.75`, `bilineal`, `fsr`, `sin-decoracion`, `sin-baba`.

## Exportar el juego

`herramientas/exportar.sh [mac win linux servidor]` (sin argumentos: todo)
exporta con los presets de `export_presets.cfg` usando las plantillas oficiales
de Godot 4.7.2 (`~/Library/Application Support/Godot/export_templates/4.7.2.stable/`;
se instalan desde el editor en *Editor → Gestionar plantillas de exportación*).
Resultado en `exportado/` (Godot la ignora por el `.gdignore`):

| Archivo | Qué es |
|---|---|
| `Ahuacaty Run.dmg` | macOS 11+ (universal Intel + Apple Silicon), firma ad hoc, ~85 MB |
| `Ahuacaty Run - Windows.zip` | Windows 10/11 x64, un solo `.exe` con los datos dentro (D3D12) |
| `Ahuacaty Run - Linux.zip` | Linux x86_64, un solo ejecutable (Vulkan) |
| `ahuacaty-servidor.zip` | servidor dedicado para Linux arm64 y x86_64 + `ahuacaty-servidor.service` |
| `SHA256SUMS.txt` | sumas para comprobar las descargas |

El preset del servidor usa el modo *Export as dedicated server* de Godot
(texturas, mallas y materiales sustituidos por marcadores) y además excluye
`sonidos/`, así pesa la mitad y no necesita GPU ni audio: se ejecuta con
`--headless`. `capturas/` queda fuera de todos los paquetes.

### Avisos al abrir y firma

- **macOS.** Godot firma el `.app` «ad hoc» (sin identidad). En la Mac donde se
  exportó abre directo; en otra Mac, Gatekeeper dice que «no se puede verificar»
  la primera vez: *Ajustes del Sistema → Privacidad y seguridad → Abrir de todos
  modos* (una vez). Para que no avise hace falta un certificado **Developer ID
  Application** (programa de desarrolladores de Apple, 99 USD/año) y notarizar:

  ```
  IDENTIDAD="Developer ID Application: Nombre (EQUIPO)" NOTARIZAR=1 \
  GODOT_MACOS_NOTARIZATION_APPLE_ID_NAME=correo@ejemplo.com \
  GODOT_MACOS_NOTARIZATION_APPLE_ID_PASSWORD=xxxx-xxxx-xxxx-xxxx \
  herramientas/exportar.sh mac
  ```

  (contraseña «para apps» generada en appleid.apple.com). Godot firma con el
  *hardened runtime*, sube el DMG a Apple, espera el veredicto y el script graba
  el ticket con `stapler`. La identidad se queda escrita en
  `export_presets.cfg`; las contraseñas solo viajan por variables de entorno.
- **Windows.** SmartScreen avisa de «editor desconocido» hasta que el `.exe`
  acumula reputación o se firma con un certificado de firma de código
  (`codesign/enable=true` en el preset y `osslsigncode`/`signtool`
  configurados en Godot). *Más información → Ejecutar de todas formas*. El
  icono del `.exe` es el de Godot porque cambiarlo necesita `rcedit`
  (`application/modify_resources`), que en macOS requiere Wine.
- **Linux.** `chmod +x ahuacaty-run.x86_64` si el zip perdió los permisos.
