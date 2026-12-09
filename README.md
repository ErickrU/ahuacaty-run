# Ahuacaty Run

Juego de parkour 3D hecho en **Godot 4.7** (GDScript) para el curso
*Creación de Videojuegos* (UTEC). Es la versión en tres dimensiones de
[«Esquiva y recoge»](https://github.com/ErickrU/esquiva-y-recoge): controlas a **Ahuacaty**, un Fall Guy
disfrazado de aguacate, que recorre circuitos de plataformas sobre un mar de
baba recogiendo nachos y coronas, esquivando a los ingredientes del guacamole
(tomates, chiles y limones) y a las trampas, hasta cruzar la portería de META.

![Jugando](docs/img/jugando_salida.jpg)

Tiene cuatro modos de juego: **Carrera** (cinco niveles con temas y mecanismos
propios), **El piso de galletas** (supervivencia sobre galletas que se
desmoronan, como Hex-A-Gone), **Fiebre de nachos** (contrarreloj de 90 s con
oleadas de chiles) y **Multijugador en línea** (carreras de hasta 8 jugadores
con tus amigos, en una sala abierta desde tu compu o en un servidor en AWS).

El informe del proyecto es [`docs/Ahuacaty Run.pdf`](docs/Ahuacaty%20Run.pdf)
(se genera con `herramientas/informe.sh`).

## Requisitos

| Para | Hace falta |
|---|---|
| Jugar y editar | [Godot 4.7](https://godotengine.org/download) o superior, versión estándar (GDScript; no hace falta .NET). Tarjeta gráfica con Vulkan, Metal o Direct3D 12 (renderizador Forward+). |
| Regenerar niveles, modelos y sonidos | Python 3.8 o superior, sin paquetes adicionales. |
| Pruebas automáticas y capturas | Godot con ventana (no vale `--headless`: renderiza de verdad). Tardan unos 3 minutos en un Mac con M5. |
| Informe en PDF | [ImageMagick 7](https://imagemagick.org) (`magick`) y Google Chrome o Chromium. |
| Exportar ejecutables | Plantillas de exportación de Godot 4.7 (Editor → Gestionar plantillas de exportación). |
| Servidor en AWS | Una cuenta de AWS propia y [AWS CLI v2](https://docs.aws.amazon.com/cli/latest/userguide/getting-started-install.html). |

Los scripts de `herramientas/` y `aws/` son `zsh` y están probados en macOS
(usan `sed -i ''` y rutas de macOS para buscar Godot y Chrome); el juego y los
generadores de Python funcionan igual en Windows y Linux. Los scripts buscan
Godot en la variable `GODOT`, en el `PATH` (`godot`) y en las instalaciones
habituales; si no lo encuentran: `GODOT=/ruta/a/godot herramientas/exportar.sh`.

## Cómo ejecutarlo

```sh
git clone https://github.com/ErickrU/ahuacaty-run.git
cd ahuacaty-run
```

1. Abre Godot, pulsa **Importar** y elige `project.godot`. La primera vez
   importa el modelo, la fuente, los sonidos y la música (unos segundos; crea la
   carpeta `.godot/`, que no se versiona).
2. Pulsa **Play** (F5 / Cmd+B). La escena principal es el menú
   (`escenas/menu_principal.tscn`): elige un modo y, en Carrera, un nivel.

Para probar un nivel o minijuego directo: abre `escenas/nivel3.tscn`,
`escenas/galletas.tscn`, etc. y usa *Ejecutar escena actual* (Cmd+R / F6).

Lo mismo desde la terminal, con `godot` en el `PATH`:

```sh
godot --headless --path . --import      # primera vez: importa los recursos (*)
godot --path .                          # jugar
godot --path . -e                       # abrir el editor
godot --path . res://escenas/nivel3.tscn   # arrancar en un nivel concreto
```

(*) En esa primera importación Godot escribe errores sobre `Fredoka.ttf` y
`tema.tres`: intenta cargar el tema antes de haber importado la fuente. Son
inofensivos y no vuelven a salir.

El juego arranca a pantalla completa; se cambia en *Ajustes* (menú principal o pausa).

## Versión descargable (sin Godot)

Los ejecutables no están en el repositorio (pesan demasiado para git): se
generan con `herramientas/exportar.sh`, que deja en `exportado/`
`Ahuacaty Run.dmg` (macOS, Intel y Apple Silicon), `Ahuacaty Run - Windows.zip`
(Windows 10/11 x64), `Ahuacaty Run - Linux.zip` (x86_64) y
`ahuacaty-servidor.zip` (servidor dedicado para Linux arm64/x86_64, sin
gráficos). Se abren como cualquier programa; la primera vez macOS y Windows
avisan porque el juego no lleva firma de un desarrollador registrado (cómo
pasar ese aviso, y cómo firmarlo si se tiene certificado, en
[`herramientas/README.md`](herramientas/README.md)).

## Pruebas

```sh
godot --path . res://capturas/capturas.tscn                     # todo: 117 comprobaciones, unos 3 min
godot --path . res://capturas/capturas.tscn -- solo=en_linea    # una sección (menu, nivel1…nivel5, galletas, fiebre, en_linea, fichas)
```

Abre el juego, lo recorre solo (teletransporta al jugador, espera, comprueba) y
escribe una línea `ok` o `FALLO` por comprobación; al final,
`=== PRUEBAS: 117, fallos: 0 ===`. De paso guarda las capturas del informe en
`docs/img/*.png`. No toques el teclado ni el ratón mientras corre.

## Controles

| Acción | Teclas |
|---|---|
| Moverse (relativo a la cámara) | W A S D o flechas |
| Girar la cámara | Ratón (se captura al jugar; Esc lo libera con la pausa) |
| Saltar (doble salto con rango 2) | Espacio |
| Dash | Shift |
| Pausa | Esc / P |

El salto tiene *coyote time* y *jump buffer*; la caída es más rápida que la
subida para que se sienta firme.

## Mecánicas

- **Puntos:** cada nacho vale 10 y cada corona 50. El HUD muestra puntos, rango,
  nachos (p. ej. `12 / 32`), coronas (`1 / 3`) y el tiempo.
- **Rangos (level up):** cada 100 puntos subes de rango con recompensa:
  rango 2 **doble salto**, rango 3 **dash casi sin espera**, y +10 % de
  velocidad por rango.
- **Villanos:** tres tipos (tomate patrullero, chile perseguidor y limón alado
  volador). Caerles encima los elimina y rebotas; tocarlos de lado es muerte.
- **Obstáculos que empujan:** barras giratorias, martillos pendulares, bumpers,
  donas gigantes, bolas de nieve y albóndigas te lanzan por los aires (y es
  fácil caer a la baba). Pinchos, carámbanos, llamaradas encendidas y la caída
  son muerte directa.
- **Plataformas y mecanismos:** fijas, móviles (una hace de ascensor), frágiles
  (se desmoronan al pisarlas y reaparecen), cintas transportadoras, discos
  giratorios, trampolines, ventiladores que elevan, el muro de puertas (solo
  las de cartón se rompen; cambian en cada intento), **hielo** en el que se
  patina, **plataformas intermitentes** que aparecen y desaparecen al ritmo y
  **placas calientes** que te disparan hacia arriba cuando están al rojo.
- **Checkpoints:** banderas que se ponen verdes. Al morir reapareces en la
  última conservando puntos, rango, coleccionables y villanos eliminados.
- **Meta:** al cruzar la portería llueve confeti, Ahuacaty celebra y aparece el
  menú final con puntuación / máxima, tiempo, muertes y récords
  (`user://records.cfg`); desde ahí pasas al siguiente nivel o vuelves al menú.
- **Menús:** menú principal (modos y selector de niveles con récords), pausa y
  fin de nivel, con la fuente Fredoka.
- **Ajustes** (botón en el menú principal y en la pausa): volumen de música y de
  efectos, sensibilidad de la cámara, invertir la cámara vertical, pantalla
  completa, calidad gráfica (resolución del 3D: nativa, 1440p o 1080p) y
  borrar récords. Se guardan en `user://ajustes.cfg` y se aplican al momento.

## Modo Carrera: los cinco niveles

| Nivel | Tema | Coleccionables | Villanos | Checkpoints | Lo nuevo | Altura |
|---|---|---|---|---|---|---|
| 1 «La pista de guacamole» | fiesta | 32 nachos + 3 coronas (470) | 2 tomates, 2 chiles, 3 limones | 4 | pinchos, barras, martillos, móviles, frágiles | 0 → 12 m |
| 2 «La fiesta de postres» | postres | 41 + 3 (560) | 1 tomate, 2 chiles, 2 limones | 5 | trampolines, cintas, bumpers, puertas, discos, ventiladores, horno de donas | 0 → 21 m |
| 3 «El congelador» | hielo | 33 + 3 (480) | 2 tomates, 1 chile, 5 limones | 4 | 13 hielos, 5 carámbanos («¡Hielazo!»), 6 intermitentes, 4 cañones de nieve | 0 → 14 m |
| 4 «La parrilla» | fuego | 36 + 2 (460) | 3 tomates, 2 chiles, 1 limón | 4 | 13 placas calientes, 10 llamaradas, 5 cañones de albóndigas, cintas rápidas | 0 → 17 m |
| 5 «La gran final» | noche | 31 + 3 (460) | 3 tomates, 2 chiles, 2 limones | 5 | todo lo anterior, estrellas y fuegos artificiales | 0 → 25 m |

Cada nivel es `escenas/nivelN.tscn`, generado por `herramientas/nivelN.py`.

![Mapa del nivel 3](docs/img/mapa3_fila1.jpg)
![Mapa del nivel 5](docs/img/mapa5_fila2.jpg)

Los niveles los generan los scripts de `herramientas/` (posiciones, tamaños y
colores de todo) y se pueden retocar después en el editor como cualquier escena.

## Minijuegos

- **El piso de galletas** (`escenas/galletas.tscn`): tres pisos de 91 galletas
  hexagonales sobre la baba. Cada galleta que pisas se desmorona medio segundo
  después y no vuelve; cuando se acaba el suelo caes al piso de abajo y, del
  último, a la baba. Gana el tiempo más largo; hay 17 nachos repartidos.
- **Fiebre de nachos** (`escenas/fiebre.tscn`): arena redonda con nachos que
  van apareciendo (ocho a la vez) y alguna corona. 90 segundos para recoger los
  que puedas; cada 20 s entra una oleada más de chiles. Si te atrapan no mueres:
  pierdes 5 segundos y la racha.

Los dos heredan de `escenas/minijuego.gd` (HUD, pausa, música, menú final con
récord), así que añadir otro es escribir `_preparar()`, `_empezar()`, `_tic()` y
`_resumen()`.

## Multijugador en línea

![Lobby](docs/img/lobby.jpg)

Hasta **8 jugadores** corren el mismo nivel de Carrera a la vez. Cada uno ve a
los demás como **fantasmas** de su color con el nombre encima; gana quien cruza
la META primero (orden de llegada según el servidor) y al final sale la tabla
con tiempos y puntos. Dos formas de jugar, las dos desde *Multijugador en
línea* en el menú principal:

- **Sala en tu compu.** Pulsa *Crear sala* (opcionalmente con clave). Tu juego
  hace de servidor **solo para tu propia máquina** salvo que marques *Permitir
  que entren por red*; entonces tus amigos de la misma red Wi-Fi entran con tu
  IP local (`192.168.x.x:7777`). Para que entren desde internet tendrías que
  abrir el puerto UDP 7777 en tu router, y para eso está la opción siguiente.
- **Servidor dedicado.** Un `ahuacaty-servidor` corriendo las 24 h en una
  máquina Linux (por ejemplo en AWS, ver abajo). Todos escriben la misma
  dirección (`IP:7777`) y la clave, y entran a la sala. El primero que entra es
  el **anfitrión**: elige el nivel y pulsa *Empezar carrera*; cuando todos
  cargan, el servidor da la salida con una cuenta atrás de 3 s.

El servidor no simula el juego: cada cliente corre su nivel completo (física,
villanos, mecanismos) y manda su posición y estado 20 veces por segundo; el
servidor lleva la sala, la salida sincronizada y el orden de llegada
(`escenas/red.gd`). Por eso un servidor pequeño basta para muchas salas y el
juego de un jugador no cambia nada. En la pausa en línea no hay *Reiniciar* y el
tiempo no se detiene; *Volver al menú* abandona la carrera.

Para abrir un servidor dedicado a mano, en cualquier máquina con el proyecto o
el binario exportado:

```
godot --headless --path . -- servidor puerto=7777 escuchar=* clave=guacamole max=8
```

Sin `escuchar=*` solo acepta conexiones de la propia máquina (así arranca
siempre por defecto). La clave también puede ir en la variable de entorno
`AHUACATY_CLAVE` para que no quede en la línea de comandos.
`capturas/probar_servidor.tscn` comprueba desde casa que un servidor responde:
`godot --headless --path . res://capturas/probar_servidor.tscn -- servidor=IP:7777 clave=...`.

### Servidor en AWS

`aws/servidor.yaml` es una plantilla de CloudFormation que levanta una
instancia EC2 pequeña (Graviton `t4g.micro`, Amazon Linux 2023) con IP fija, el
servidor instalado como servicio `systemd` y **un solo puerto abierto: el UDP
del juego**. La administración es por SSM Session Manager, sin SSH. La clave de
la sala se guarda cifrada en SSM Parameter Store, no en la plantilla.
`aws/desplegar.sh` hace todo desde la terminal (sube el binario a un bucket
privado, despliega, para/arranca la instancia para no pagar de más, enseña el
registro). Guía completa y costos en [`aws/README.md`](aws/README.md).

## Aspecto y rendimiento

- Todo lo que se ve (plataformas, pilares, trampas, villanos, coleccionables,
  decorado) se construye con **mallas de aristas redondeadas** generadas en
  código (`escenas/mallas.gd`): cajas, cilindros y conos redondeados,
  extrusiones con bisel (nachos, estrellas, corazones). Los modelos compuestos
  se combinan en una sola malla al cargar, así cada tomate o nacho cuesta un
  objeto en vez de doce.
- El 3D se renderiza como mucho a 1440 px de alto y se reescala a la ventana
  (`escenas/graficos.gd`): en un monitor 5K a pantalla completa pasa de ~43 a
  más de 100 fps en un M5, con la interfaz siempre nítida. Se mide con
  `capturas/rendimiento.tscn`.
- Cada nivel tiene su ambiente (`escenas/entorno.gd`): colores de la baba, del
  cielo y de la niebla, decorado temático (`decoracion.gd`: fiesta, postres,
  hielo, parrilla) y modo noche con estrellas.
- Música: ocho pistas de Kevin MacLeod (incompetech.com, CC BY 4.0), una por
  nivel y minijuego más la del menú (`sonidos/musica_*.ogg`, créditos en
  `sonidos/CREDITOS.txt` y en el menú). Los 33 efectos WAV los sintetiza
  `herramientas/sonidos.py`; el salto es un «¡hup!» con cuerpo y soplo de aire
  (senos con pocos armónicos + ruido filtrado), no un bip de 8 bits.
- Audio por buses: los efectos van al bus «Efectos» y la música al bus
  «Musica» (los crea `escenas/ajustes.gd`), que es lo que mueven los
  deslizadores de Ajustes.

## Estructura del proyecto

```
escenas/        escenas y scripts del juego (ver docs/ARQUITECTURA.md)
escenas/materiales/  shaders (cuadros, baba, cinta, sectores)
modelos/        villanos, coleccionables, bandera y portería (generados)
personaje/      el Fall Guy (PERSONAJE 1.glb + texturas) y su escena
fuentes/        Fredoka (SIL OFL) y sus variaciones; interfaz/ el tema de la UI
sonidos/        efectos WAV generados, música OGG y CREDITOS.txt
capturas/       escenas que generan las imágenes del informe, prueban las mecánicas y miden fps
herramientas/   generadores (niveles, modelos, sonidos), informe PDF y exportación; Godot los ignora
aws/            plantilla CloudFormation, servicio systemd y script para el servidor dedicado en AWS
exportado/      salida de herramientas/exportar.sh (DMG, zips, servidor); Godot la ignora
docs/           informe (HTML + PDF), imágenes y documentación
_prototipo_anterior/  las escenas de prueba originales (Godot las ignora)
export_presets.cfg   presets de exportación (macOS, Windows, Linux, servidor dedicado)
LICENSE         licencia MIT
icon.png        icono del juego (lo genera capturas.gd a partir de la ficha de Ahuacaty)
```

## Herramientas

- `python3 herramientas/modelos.py` regenera `modelos/*.tscn` y las escenas de
  las entidades (`escenas/nacho.tscn`, `villano.tscn`, `carambano.tscn`...).
- `python3 herramientas/nivel1.py` … `nivel5.py` regeneran los niveles.
- `python3 herramientas/sonidos.py` regenera `sonidos/*.wav` (sin dependencias).
- `herramientas/informe.sh --capturas` lanza Godot con `capturas/capturas.tscn`
  (saca las capturas a `docs/img/` y ejecuta 117 comprobaciones del menú, los
  ajustes, los cinco niveles, los minijuegos y una carrera en línea completa
  con servidor y dos clientes en el mismo proceso) y después imprime
  `docs/informe.html` a `Ahuacaty Run.pdf`. Sin `--capturas` solo monta el PDF
  con las imágenes que ya hay. Para repetir una sola sección:
  `godot --path . res://capturas/capturas.tscn -- solo=en_linea,fichas`.
- `godot --path . res://capturas/rendimiento.tscn -- [nivel=3] [sin-glow] ...`
  mide fps, draw calls y objetos en varios puntos del circuito.
- `herramientas/informe.sh` deja el PDF público en `docs/`. Si defines
  `MATRICULA=...` (o un archivo `.matricula`, que git ignora) genera además la
  copia para entregar en el curso, con la matrícula, en la carpeta de arriba.
- `herramientas/exportar.sh [mac win linux servidor]` exporta el juego con los
  presets de `export_presets.cfg` a `exportado/` (firma ad hoc en macOS; con
  `IDENTIDAD=...` y `NOTARIZAR=1` firma y notariza de verdad).
- `aws/desplegar.sh crear|estado|parar|arrancar|actualizar|consola|borrar`
  administra el servidor dedicado en AWS (ver `aws/README.md`).

## Créditos y licencias

- **Código, diseño de niveles, modelado de villanos/objetos y efectos de
  sonido:** Erick Alexander Rangel Urbina.
- **Personaje:** Ahuacaty, modelado y animado en Blender
  (`personaje/PERSONAJE 1.glb`).
- **Música:** Kevin MacLeod ([incompetech.com](https://incompetech.com)),
  licencia [Creative Commons: By Attribution 4.0](http://creativecommons.org/licenses/by/4.0/):
  «Monkeys Spinning Monkeys», «Funk Game Loop», «Groove Grove», «Pixelland»,
  «Disco Medusae», «Wallpaper», «Fluffing a Duck» y «Run Amok». Si reutilizas
  las pistas tienes que mantener esa atribución (`sonidos/CREDITOS.txt`).
- **Fuente:** [Fredoka](https://fonts.google.com/specimen/Fredoka) (SIL Open
  Font License 1.1, ver `fuentes/OFL.txt`).
- **Motor:** [Godot Engine](https://godotengine.org/) 4.7 (Forward+, Jolt
  Physics), licencia MIT. Los ejecutables exportados incluyen el motor.

### Licencia

[MIT](LICENSE) © 2026 Erick Alexander Rangel Urbina. Puedes usar, copiar,
modificar y redistribuir el código, las escenas, los niveles, los modelos
(incluido el personaje), los efectos de sonido y la documentación de este
proyecto, también con fines comerciales, **siempre que conserves el aviso de
copyright y la licencia**, es decir, que digas que el original es mío.

Lo que no es mío mantiene su propia licencia y no queda cubierto por la MIT:
la música de Kevin MacLeod (`sonidos/musica_*.ogg`, CC BY 4.0: hay que
atribuírsela a él), la fuente Fredoka (`fuentes/`, OFL 1.1) y el motor Godot
incluido en los ejecutables (MIT de sus autores).

Proyecto escolar hecho por afición. «Fall Guys» es una marca de Mediatonic /
Epic Games; este juego se inspira en su estilo, no usa ningún recurso suyo y no
está afiliado ni respaldado por ellos.
