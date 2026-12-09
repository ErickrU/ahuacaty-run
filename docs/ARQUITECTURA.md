# Arquitectura del código

Guía de cómo está organizado el juego: qué hace cada escena/script, cómo se
comunican y cómo extenderlo. Sigue la misma estructura que «Esquiva y recoge»
(2D); lo que cambia es la física y las entidades 3D.

## Flujo de una partida

```
Menú principal (menu_principal.tscn)
   ├─ Carrera ──> selector de niveles ──> Partida.jugar_nivel(i)
   │                                        └─> Nivel (nivel.gd orquesta)
   │        ├─ recoger nachos/coronas ──> puntos ──> rangos (doble salto, dash...)
   │        ├─ checkpoint ──> guarda posición + cámara + puntos + rango + recogidos + eliminados
   │        ├─ morir (caer a la baba / villano / pinchos / carámbano / llamarada)
   │        │    └─> animación + pantalla oscura ──> recarga la escena
   │        │         └─> reaparece en el checkpoint (si hay)
   │        └─ portería META
   │             └─> confeti + celebración ──> menú final (récords)
   │                  ├─ Siguiente nivel ──> Partida.jugar_nivel(i + 1)   (en el 5 el botón dice «¡Último nivel!»)
   │                  └─ Volver al menú ──> Partida.ir_al_menu()
   ├─ El piso de galletas ──> Partida.jugar_modo("galletas") ──> galletas.tscn (minijuego.gd)
   ├─ Fiebre de nachos ────> Partida.jugar_modo("fiebre")   ──> fiebre.tscn   (minijuego.gd)
   │                             └─> terminar() ──> menú final con récord ──> Volver al menú
   └─ Multijugador en línea ──> lobby_panel.tscn (crear sala / conectar a un servidor)
          └─ el anfitrión elige nivel y pulsa Empezar ──> Red._empezar_carrera (todos) ──> Partida.jugar_nivel(i)
               └─> Nivel en línea: congelado hasta la salida ──> cuenta atrás ──> carrera con fantasmas
                    ├─ META ──> Red.llegue() ──> puesto ──> cuando llegan todos (o se acaba el tiempo extra) resultados
                    └─ Volver al lobby ──> menú principal con el lobby abierto (sigue conectado)
```

La pausa (Esc/P) puede entrar en cualquier momento del nivel o minijuego y
libera el ratón.

## Autoloads

| Nombre | Archivo | Responsabilidad |
|---|---|---|
| `Graficos` | `graficos.gd` | Limita la resolución del render 3D a 1440 px de alto (escalado bilineal) según el tamaño real de la ventana. |
| `Partida` | `partida.gd` | Catálogo de niveles (`NIVELES`: id, nombre, escena, color, resumen) y modos (`MODOS`); `nivel(i)`, `modo(id)`, `jugar_nivel(i)`, `jugar_modo(id)` e `ir_al_menu()`. Recuerda el modo y nivel actuales para el menú final. |
| `Ajustes` | `ajustes.gd` | Opciones del jugador en `user://ajustes.cfg`: `volumen_musica`, `volumen_efectos` (buses de audio «Musica» y «Efectos», creados aquí), `sensibilidad`, `invertir_camara` (las lee `jugador.gd`), `pantalla_completa` y `calidad` (altura máxima del 3D vía `Graficos.limitar_altura`); también `nombre_jugador` y `direccion_servidor` para el lobby. `aplicar()`, `guardar()`, `cargar()`. |
| `Red` | `red.gd` | Multijugador: sala, conexión y protocolo (ver «Multijugador en línea»). El mismo script hace de servidor (`iniciar_servidor`) o de cliente (`conectar`); el autoload es siempre el cliente de este juego y, si se crea una sala local, cuelga otra instancia en `/root/ServidorLocal` con su propia `SceneMultiplayer`. Arranca como servidor dedicado si el proceso recibe `-- servidor`. |

## Capas de colisión

| Capa | Valor | Quién |
|---|---|---|
| 1 | 1 | Mundo: plataformas, postes, pinchos (base), marcos, muros, placas, galletas |
| 2 | 2 | Jugador |
| 3 | 4 | Villanos (solo chocan con el mundo) |

Las zonas (`Area3D`) de coleccionables, checkpoints, meta, pinchos, golpes,
villanos, proyectiles y mecanismos tienen `collision_mask = 2`: solo reaccionan
al jugador. La cámara (`SpringArm3D`) solo choca con la capa 1. Las plataformas
resbaladizas están además en el grupo `hielo`, que el jugador detecta con un rayo
bajo los pies.

## Escenas y scripts

### Nivel

| Archivo | Responsabilidad |
|---|---|
| `nivel1.tscn` … `nivel5.tscn` | Los niveles, generados por `herramientas/nivel1.py` … `nivel5.py` (todos usan `nivel_base.py`). Nodos agrupados en Plataformas, Coleccionables, Villanos, Checkpoints, Trampas, Mecanismos, más Meta, Jugador, Entorno y (nivel 5) FuegosArtificiales. |
| `nivel.gd` | **El orquestador.** HUD, puntos y rangos, meta, checkpoints, perder, pausa, menú final, récords, transiciones y música (`musica`, por defecto `musica_<nivel_id>`). Si `siguiente_nivel` está vacío busca el siguiente en `Partida.NIVELES`. |
| `entorno.tscn` / `entorno.gd` | Cielo procedural, sol con sombras, niebla, bloom, la baba (plano con shader + burbujas) y el decorado. Exports: `tema` (0 fiesta, 1 postres, 2 hielo, 3 parrilla), `noche` (sol bajo azulado, ambiente oscuro, estrellas), colores de baba, cielo y niebla. |
| `decoracion.gd` | Nubes, pilares inflables, globos, estrellas y corazones; según el tema añade donas, piruletas y helados (1), icebergs, muñecos de nieve y cristales (2) o pimientos, parrillas y botes de salsa (3). Semilla fija, sin colisión, mallas combinadas por variante. |
| `fuegos_artificiales.gd` | Decorado del nivel nocturno: cada `intervalo` un cohete sube desde la baba y explota en chispas de colores con un destello. |

### Jugador y entidades

| Archivo | Responsabilidad |
|---|---|
| `jugador.tscn` / `jugador.gd` | Movimiento relativo a la cámara (aceleración distinta en suelo, aire y hielo), salto (coyote, buffer, doble), dash, empujones (`empujar`), lanzamientos (`lanzar`), arrastre y viento de los mecanismos, cámara con `SpringArm3D`, squash & stretch, polvo, sacudida, muerte y celebración. |
| `../personaje/fall_guy.tscn` | El modelo `PERSONAJE 1.glb` (animaciones `Idle` y `WALK`). Mira hacia +Z. |
| `plataforma.gd` | Plataforma fija; `@tool`, construye malla redondeada y colisión desde `tamano`, `color`, `patron` y `radio`. Con `resbaladiza` usa el material de hielo y entra en el grupo `hielo`. Comparte materiales (`material_para`) y mallas (`malla_para`). |
| `plataforma_movil.gd` | `AnimatableBody3D` que va y viene (`desplazamiento`, `duracion`, `espera`). |
| `plataforma_fragil.gd` | Tiembla al pisarla, cae y desaparece (`retardo`), reaparece (`reaparece`). |
| `plataforma_intermitente.gd` | Aparece y desaparece por ciclos (`periodo`, `fase`, `fraccion_visible`); parpadea medio segundo antes de irse y sin estar no tiene colisión. |
| `coleccionable.gd` | Nacho (10) y corona (50): giro, flote, pop, chispas, "+N" y sonido. `nacho.tscn` y `corona.tscn` lo configuran. |
| `villano.tscn` / `villano.gd` | Tres tipos (`tipo`): patrulla (tomate), perseguidor (chile) y volador (limón). Rayo de borde, límites de patrulla, pisotón. |
| `checkpoint.gd` | Bandera que se pone verde (material propio, luz, confeti) y registra el punto de reaparición. |
| `pinchos.gd` | `@tool`; rejilla de conos redondeados (`columnas`, `filas`) y zona mortal. |
| `barra_giratoria.gd` | `@tool`; barra redondeada que gira (`longitud`, `velocidad_grados`) y empuja: v = ω × r. |
| `martillo.gd` | Péndulo (`amplitud_grados`, `periodo`, `fase`) que empuja en la dirección del vaivén. |
| `meta.gd` | Portería: para el reloj, confeti continuo, celebración + órbita de cámara, y avisa al nivel. |
| `fantasma.tscn` / `fantasma.gd` | Rival en línea: el modelo de Ahuacaty teñido del color del jugador (`pintar`, superficies sin textura) con su nombre en un `Label3D`; interpola posición y giro hacia el último estado recibido (`SUAVIZADO`), se teletransporta si el salto es grande, anima caminar/quieto y se oculta mientras el rival está muerto. No colisiona con nada. |

### Mecanismos del nivel 2

| Archivo | Responsabilidad |
|---|---|
| `trampolin.gd` | Lona que llama a `jugador.lanzar(impulso)`; se hunde y rebota. |
| `ventilador.gd` | Columna de aire (`altura`, `radio`): cada paso de física pone `jugador.viento`, que el jugador usa en vez de la gravedad. Aspas y partículas. |
| `cinta.gd` | Cinta con shader de flechas; cada paso suma `velocidad` al `jugador.arrastre` de quien está encima (en el suelo). |
| `disco.gd` | Disco de sectores que gira; aplica como arrastre la velocidad tangencial ω × r. La colisión es un cilindro fijo. |
| `bumper.gd` | Píldora que al tocarla llama a `empujar` alejando del centro; se aplasta y brilla. |
| `puertas.gd` | Muro con `puertas` hojas; `falsas` de ellas (al azar o con `semilla`) son `Area3D` que se rompen al pasar, el resto `StaticBody3D` que frenan con un empujoncito. |
| `rodillo.gd` | Horno al fondo (`largo`) que lanza donas cada `intervalo` por `carriles` al azar; cada dona es una malla combinada + `Area3D` que empuja hacia atrás. |

### Mecanismos de los niveles 3, 4 y 5

| Archivo | Responsabilidad |
|---|---|
| `carambano.gd` | Arco sobre el camino (`altura`, `ancho`) con un carámbano colgando. Al pasar por debajo tiembla (`retardo`) y cae a `velocidad_caida`; tocarlo es muerte, si no se hace añicos y vuelve a crecer (`reaparece`). |
| `lanzador.gd` | Cañón (`tipo` NIEVE o ALBONDIGA) que dispara proyectiles en parábola hacia −Z local cada `intervalo` (`angulo`, `fase`). Con `alcance` > 0 la velocidad se calcula para que el primer bote caiga a esa distancia horizontal (el generador pone `|z|`, el centro del camino, así cruzan a la altura del jugador); con 0 se usa `velocidad`. Los proyectiles rebotan una vez y se deshacen; al tocar al jugador lo `empujar`an con `fuerza`. |
| `placa_caliente.gd` | Plancha que cicla fría → aviso → caliente (`periodo`, `fase`, `fraccion_caliente`, `fraccion_aviso`). Caliente y con el jugador encima llama a `jugador.lanzar(impulso)` con chisporroteo. |
| `llamarada.gd` | Quemador que enciende una columna de fuego (`periodo`, `duracion`, `fase`, `altura`); encendida es zona mortal, un segundo antes avisa con chispas y brillo. |

### Minijuegos

| Archivo | Responsabilidad |
|---|---|
| `minijuego.gd` | Base de los minijuegos: HUD, pausa, música, reloj, menú final con récord (`mostrar_resumen`) y vuelta al menú. Cada minijuego rellena `_preparar()`, `_empezar()`, `_tic(delta)` y `_resumen()` y llama a `terminar()`. Con `tiempo_mas_largo_es_mejor` el récord es el tiempo más largo. |
| `galletas.tscn` / `galletas.gd` | «El piso de galletas»: `pisos` de hexágonos (`radio_piso` anillos, `tamano_hex`) que se desmoronan `retardo_caida` después de pisarlos y no vuelven; caídas aleatorias, nachos, cuenta de galletas en el HUD. Acaba al caer a la baba. |
| `fiebre.tscn` / `fiebre.gd` | «Fiebre de nachos»: arena de `radio_arena` con `nachos_simultaneos` nachos y coronas ocasionales; `duracion` segundos, una oleada de chiles cada `cada_oleada`; un chile quita `penalizacion` segundos y corta la racha. |

### Interfaz

| Archivo | Responsabilidad |
|---|---|
| `menu_principal.tscn` / `menu_principal.gd` | Escena inicial: tarjetas de los modos con descripción y récord, selector de niveles de Carrera, controles y créditos de la música. Suena `musica_menu`. |
| `hud.tscn` / `hud.gd` | Marcador (puntos, rango, nachos, coronas, tiempo), mensajes grandes, avisos y pantalla de derrota. Los minijuegos cambian las etiquetas (racha, galletas). |
| `pausa.tscn` / `pausa.gd` | Menú de pausa: continuar, reiniciar, ajustes, volver al menú, salir. |
| `ajustes_panel.tscn` / `ajustes_panel.gd` | Panel de ajustes (deslizadores de música, efectos y sensibilidad; botones que alternan invertir cámara, pantalla completa y calidad; borrar récords con confirmación). Cambia `Ajustes`, aplica y guarda al momento; emite `cerrar`. Lo abren el menú principal (en el centro, en lugar de las tarjetas) y la pausa (en lugar de su panel). |
| `menu_final.tscn` / `menu_final.gd` | Fin de nivel: puntuación / máxima, tiempo, muertes, récords y botones (`Siguiente nivel`, `¡Último nivel!`, `Volver al menú`). `mostrar_resumen(titulo, subtitulo, filas, texto_boton, encabezados)` lo reutilizan los minijuegos y la tabla de resultados en línea. |
| `lobby_panel.tscn` / `lobby_panel.gd` | Panel de *Multijugador en línea*: nombre, servidor (`host:puerto`) y clave; *Conectar*, *Crear sala* (con la casilla *Permitir que entren por red*), lista de jugadores con su color, selector de nivel (solo el anfitrión) y *Empezar carrera*. Escucha las señales de `Red` y muestra `Red.ultimo_motivo` al volver. |
| `servidor.tscn` / `servidor.gd` | Pantalla del servidor dedicado: estado de la sala y registro de eventos (`Red.registro`). Sin ventana (`--headless`) el registro sale por la consola. Si se abre a mano (F6) levanta un servidor solo en loopback. |
| `../interfaz/tema.tres` | Tema: fuente Fredoka (`fuentes/`), botones rosas redondeados con foco amarillo. |

### Utilidades (sin escena, se usan con `preload`)

| Archivo | Responsabilidad |
|---|---|
| `mallas.gd` | Mallas redondeadas: `caja_redondeada`, `cilindro_redondeado`, `cono_redondeado`, `revolucion`, `extrusion` con bisel (`contorno_triangulo/estrella/corazon/redondeado`) y `combinar` (junta las MeshInstance3D de un modelo en una malla con una superficie por material, con caché por clave). Godot usa sentido horario para las caras frontales; `_triangulo` lo garantiza. |
| `malla_redondeada.gd` | `MeshInstance3D` `@tool` que construye su malla desde `tipo`, `tamano`, `radio` y `material`; lo usan los modelos generados en Python. |
| `modelo_estatico.gd` | Raíz de un modelo: al cargar combina sus mallas (salvo `excluir`). |
| `sfx.gd` | `Sfx.tocar("nacho")`, `Sfx.musica("musica_nivel3")` (busca `.ogg`, `.mp3` o `.wav` en `sonidos/`, en bucle), `Sfx.volumen_musica(db)`. Los efectos van al bus «Efectos» y la música al bus «Musica» (si existen). |
| `efectos.gd` | Chispas, polvo, fuente, confeti, texto flotante (`Label3D`) y onda en el suelo. |
| `controles.gd` | Registra las acciones de entrada y da el texto de los controles. |
| `transicion.gd` | Fundido a negro entre escenas. |
| `registros.gd` | Récords por nivel y minijuego en `user://records.cfg`. |

## Multijugador en línea

Modelo **«fantasmas»**: cada cliente simula su nivel completo (física, villanos,
mecanismos, muertes, puntos) exactamente igual que en un jugador; lo único que
viaja por la red es *dónde está y qué hace* cada uno. El servidor no carga
niveles: lleva la sala, da la salida a la vez a todos y decide el orden de
llegada. Por eso el servidor dedicado se exporta sin texturas ni sonidos y corre
en una instancia mínima, y por eso el juego de un jugador no cambia.

```
cliente ──_registrar(version, nombre, clave)──> servidor ──_bienvenida / _rechazado──> cliente
        ──_elegir_nivel(i), _empezar()──────>   (solo el anfitrión, en el lobby)
        <─_lista(jugadores), _empezar_carrera(nivel)── todos
        ──_listo_para_salir()──────────────>   (cuando el nivel ha cargado)
        <─_salida()──────────────────────────── cuando todos están listos (o pasan ESPERA_CARGA s)
        ──_estado_jugador(pos, giro, bits)──>   20 veces/s, canal 1 sin fiabilidad
        <─_estado_remoto(id, pos, giro, bits)── reenviado a los demás
        ──_llegue(tiempo, puntos, muertes)──>   <─_puesto(n)──
        <─_resultados(lista ordenada)─────────── cuando llegan todos, TIEMPO_EXTRA tras el primero o DURACION_MAXIMA
```

- **Transporte:** `ENetMultiplayerPeer` (UDP) y RPC de Godot. Las posiciones van
  `unreliable_ordered` en el canal 1 (si se pierde un paquete llega el siguiente);
  todo lo demás, fiable. Cada paquete de estado son 3 floats de posición, el giro
  y una máscara de bits (`CAMINANDO`, `MUERTO`, `CELEBRANDO`).
- **Un solo script, dos papeles.** `red.gd` comprueba `es_servidor` y
  `multiplayer.get_remote_sender_id()` en cada RPC: el servidor ignora órdenes
  de quien no es el anfitrión o fuera del estado correcto (`Estado.LOBBY`,
  `CARGANDO`, `CARRERA`), y los clientes solo aceptan RPC que vengan del id 1.
- **Sala local = servidor en el mismo proceso.** `crear_sala_local()` cuelga un
  nodo `/root/ServidorLocal` con otra `SceneMultiplayer` (`get_tree().set_multiplayer`)
  y dentro otro `red.gd` como servidor; el autoload se conecta a él como un
  cliente más por loopback. Las pruebas automáticas usan lo mismo para montar
  servidor + dos clientes en un proceso (`/root/Cliente<nombre>`, puerto 7799).
- **Orden de llegada del servidor, no tiempo del cliente.** Cada cliente mide su
  tiempo con su reloj; el puesto lo decide el orden en que el servidor recibe
  `_llegue`. Los resultados se ordenan por ese `orden` (los que llegaron), luego
  los que abandonaron.
- **Privado por defecto.** El servidor escucha en `127.0.0.1` salvo que se pida
  `escuchar=*` (línea de comandos) o se marque la casilla del lobby. Clave de
  sala opcional, versión de protocolo obligatoria, nombres saneados y acotados
  (`limpiar_nombre`, 16 caracteres), máximo de jugadores, y quien entra con la
  carrera empezada solo mira. En el servidor dedicado la clave llega por
  `AHUACATY_CLAVE` para no dejarla en la línea de comandos.
- **En el nivel** (`nivel.gd`, `en_linea = true`): el jugador queda congelado
  hasta `Red.salida`, cuenta atrás de 3 s, `_physics_process` manda el estado
  cada `FRAMES_POR_ENVIO` frames, al cruzar la META llama a `Red.llegue` y espera
  el puesto; la pausa no detiene el árbol y no ofrece *Reiniciar*
  (`pausa.modo_en_linea()`); *Volver* abandona la carrera.

### Exportación y servidor en AWS

- `export_presets.cfg`: macOS (universal, DMG, firma ad hoc o Developer ID),
  Windows x64 (pck embebido, D3D12), Linux x86_64 y dos presets de servidor
  dedicado (arm64 y x86_64, modo *dedicated server* de Godot + sin `sonidos/`).
  `capturas/` no se exporta. `herramientas/exportar.sh` los ejecuta y empaqueta.
- `aws/servidor.yaml`: una EC2 Graviton con IP fija, grupo de seguridad con solo
  el UDP del juego (el CIDR lo decide quien despliega), rol mínimo (SSM, leer el
  zip del bucket privado y el parámetro cifrado de la clave), IMDSv2 y disco
  cifrado; el user-data instala `aws/ahuacaty-servidor.service` (usuario sin
  privilegios, `ProtectSystem=strict`). `aws/desplegar.sh` orquesta todo con la
  AWS CLI. `capturas/probar_servidor.tscn` verifica un servidor real.
- `application/run/flush_stdout_on_print=true` para que el registro del servidor
  salga al momento en `journalctl` (sin eso libc lo guarda en bloques de 4 KB).

## Decisiones de diseño

- **Estado que sobrevive a los reinicios.** Morir recarga la escena, así que lo
  que debe persistir vive en variables `static` de `nivel.gd` (`muertes`,
  `tiempo_intentos_previos`, `checkpoint`, `partida_iniciada`). Lo que debe
  sobrevivir al cambio de escena (modo y nivel elegidos) vive en el autoload
  `Partida`.
- **Comunicación entidad → nivel.** Las entidades llaman a
  `get_tree().current_scene` y comprueban `has_method(...)`
  (`recoger_coleccionable`, `perder`, `activar_checkpoint`, `enemigo_eliminado`).
  Así el mismo nacho o chile sirve en un nivel y en un minijuego, que responden
  distinto (en Fiebre `perder` quita segundos en vez de matar).
- **Identidad de los nodos por ruta.** Los coleccionables recogidos y villanos
  eliminados se recuerdan por su ruta relativa al nivel
  (`Coleccionables/Nacho7`), que es estable tras recargar la escena.
- **Empujes externos deterministas.** Cintas, discos y ventiladores no dependen
  del motor de físicas: escriben `arrastre` / `viento` en el jugador y este los
  consume en su propio paso de física. Barras, martillos, bumpers, donas y
  proyectiles usan `empujar(impulso, duracion, sonido)`; trampolines y placas
  `lanzar(impulso)`: el jugador pierde el control un instante y el castigo real
  es caer a la baba.
- **Hielo por rayo, no por colisiones.** Con el *floor snap* de
  `move_and_slide` las colisiones de suelo no son fiables para saber qué se
  pisa; el jugador lanza un rayo corto bajo los pies y mira si el cuerpo está en
  el grupo `hielo`.
- **Modelos con primitivas, redondeados y combinados.** Villanos, coleccionables,
  bandera, portería y mecanismos son escenas de `MeshInstance3D` (esferas, toros
  y piezas `malla_redondeada`) generadas por `herramientas/modelos.py`; al
  cargar, `modelo_estatico.gd` las junta en una malla compartida por todas las
  copias. Las piezas que se animan por separado (alas del limón, tela de la
  bandera, la llama, el carámbano) se excluyen. Todos miran hacia +Z, como el
  Fall Guy; los cañones disparan hacia −Z local y se giran con el nodo.
- **Ciclos que avisan.** Todo lo que actúa por ciclos (intermitentes, placas,
  llamaradas, carámbanos) tiene una fase de aviso visible y sonora (parpadeo,
  chisporroteo, temblor) para que el jugador pueda leer el ritmo; las fases se
  escalonan desde el generador del nivel.
- **Mecanismos `@tool` que se construyen solos.** Plataformas, pinchos, barra,
  trampolín, ventilador, cinta, bumper, disco, placa, llamarada, carámbano e
  intermitente generan malla y colisión desde sus exports; se ven en el editor y
  basta cambiar un número.
- **Rendimiento.** La resolución 3D se limita con `graficos.gd`, el SSAO está
  apagado, el glow usa reescalado lineal y las mallas combinadas reducen los
  objetos por frame a la mitad. `capturas/rendimiento.tscn` imprime fps, draw
  calls y objetos; en un M5 con monitor 5K pasó de 43 a ~105 fps.
- **Música con licencia.** Las pistas son de Kevin MacLeod (CC BY 4.0); la
  atribución está en `sonidos/CREDITOS.txt`, en el menú y en el informe.
- **Volumen por buses, no por reproductor.** El juego ya ajusta volúmenes
  puntuales (baja la música en pausa, cada efecto tiene su dB); los ajustes del
  jugador se aplican encima, en los buses «Musica» y «Efectos», así no se pisan.
- **Fantasmas en vez de servidor autoritativo.** Simular el nivel en el
  servidor (física de Jolt, villanos, mecanismos sincronizados) y reconciliar a
  los clientes eran semanas de trabajo y un servidor caro; para carreras entre
  amigos basta con ver dónde van los demás y que el servidor decida el orden de
  llegada. El precio es que cada cliente confía en sí mismo (un cliente
  modificado podría mentir sobre su posición o su tiempo), aceptable aquí.
- **Pantalla completa en macOS.** Salir de pantalla completa es una animación:
  no hay que mover la ventana hasta que acabe, y para volver se usa
  `WINDOW_MODE_EXCLUSIVE_FULLSCREEN` (la «normal» deja la ventana del tamaño que
  tenía). Las posiciones son globales: con varios monitores hay que sumar el
  origen de la pantalla.

## Cómo crear un nivel nuevo

1. Copia `herramientas/nivel5.py` a `nivel6.py`, cambia el nombre, el `nivel_id`
   y la salida (`escenas/nivel6.tscn`), y diseña los tramos con los métodos de
   `Nivel` (`plat` con `hielo=True`, `nacho`, `corona`, `villano`, `checkpoint`,
   `pinchos`, `barra`, `martillo`, `movil`, `fragil`, `trampolin`, `ventilador`,
   `cinta`, `bumper`, `puertas`, `disco`, `rodillo`, `carambano`, `intermitente`,
   `lanzador`, `placa`, `llamarada`, `fuegos`, `meta`). Elige `tema`, `noche` y
   colores en `entorno(...)`. También puedes arrastrar las escenas a mano en el
   editor.
2. Añádelo a `Partida.NIVELES` (`escenas/partida.gd`) con su id, nombre, escena,
   color y resumen: el menú, el «Siguiente nivel» y los récords salen de ahí.
3. Ajusta `limite_caida_y` si el nivel baja más que el actual.
4. Pon una pista `sonidos/musica_nivel6.ogg` (o indica otra en el export
   `musica` del nivel) y, si corresponde, su crédito en `CREDITOS.txt`.

Para un minijuego nuevo: hereda de `minijuego.gd`, rellena `_preparar()`,
`_empezar()`, `_tic(delta)` y `_resumen()`, llama a `terminar()` cuando acabe y
añádelo a `Partida.MODOS`.

## Ajustar la dificultad (Inspector, sin código)

- **Nivel:** `puntos_por_rango`, `velocidad_extra_por_rango`, `limite_caida_y`,
  `espera_tras_perder`, `musica`.
- **Jugador:** `speed`, `jump_velocity`, `gravedad`, `gravedad_caida`,
  `coyote_time`, `jump_buffer`, `dash_speed`, `dash_cooldown`,
  `aceleracion_hielo`, `distancia_camara`, `sensibilidad_mouse` (se multiplica
  por `Ajustes.sensibilidad`).
- **Villano:** `tipo`, `speed`, `eje`, `distancia`, `rango_persecucion`,
  `factor_persecucion`, `amplitud_vuelo`, `frecuencia_vuelo`, `altura_vuelo`.
- **Barra / martillo / bumper / donas / cañones:** `velocidad_grados` o
  `periodo`, `amplitud_grados`, `fuerza`, `fuerza_vertical`, `intervalo`,
  `carriles`, `alcance` (dónde cae el primer bote; `velocidad` solo si es 0),
  `angulo`. Ojo: en Godot `rotation.x` positivo levanta la boca de algo que
  apunta a −Z; con el signo al revés los cañones disparaban al suelo.
- **Plataformas y mecanismos:** `desplazamiento`, `duracion`, `espera` (móvil);
  `retardo`, `reaparece` (frágil, carámbano); `velocidad` (cinta, disco);
  `impulso` (trampolín, placa); `altura`, `velocidad_subida` (ventilador);
  `puertas`, `falsas`, `semilla` (muro); `periodo`, `fase`, `fraccion_visible`
  (intermitente); `fraccion_caliente` (placa); `duracion`, `altura` (llamarada).
- **Puentes intermitentes:** la `fase` es cuánto lleva avanzado el ciclo al
  empezar, así que una plataforma con más fase se apaga *antes*. Para que el
  puente se encienda en orden hacia la meta (desde una se espera a que aparezca
  la siguiente) la fase debe *bajar* de una plataforma a la siguiente
  (`fase=(periodo - i * lag) % periodo`, como en el nivel 5); si sube, la ola
  corre hacia el jugador y hay que cruzar a saltos seguidos (nivel 3, más tarde
  en el circuito y en plano). El margen para saltar es `periodo * fraccion -
  lag` segundos.
- **Minijuegos:** `pisos`, `radio_piso`, `retardo_caida` (galletas);
  `duracion`, `cada_oleada`, `penalizacion`, `nachos_simultaneos` (fiebre).

## Convenciones

- Código y nombres en español; sangría con tabuladores (estándar GDScript).
- `docs/`, `herramientas/`, `aws/`, `exportado/` y `_prototipo_anterior/` tienen
  `.gdignore`: Godot no los importa.
