# Servidor dedicado en AWS

Qué hay aquí:

- `servidor.yaml`: plantilla de CloudFormation. Crea una instancia EC2
  (Graviton `t4g.micro` por defecto, Amazon Linux 2023, disco cifrado de 8 GB)
  con IP fija, un rol con los permisos mínimos, un grupo de seguridad con **un
  solo puerto de entrada (UDP 7777)** y el servidor instalado como servicio
  `systemd` que arranca solo. No hay SSH: se administra con SSM Session Manager.
- `ahuacaty-servidor.service`: el servicio. Corre como usuario sin privilegios
  (`ahuacaty`), con el sistema de archivos en solo lectura salvo su carpeta de
  datos, y se reinicia si se cae. Va dentro de `exportado/ahuacaty-servidor.zip`.
- `desplegar.sh`: hace los pasos con la AWS CLI.

## Antes de empezar

1. Una cuenta de AWS tuya (no de trabajo) y la
   [AWS CLI v2](https://docs.aws.amazon.com/cli/latest/userguide/getting-started-install.html)
   con credenciales (`aws configure` o `aws login`). Para la consola remota,
   `brew install --cask session-manager-plugin`.
2. El binario del servidor: `herramientas/exportar.sh servidor` deja
   `exportado/ahuacaty-servidor.zip`.
3. Decidir la región. `mx-central-1` (Querétaro) es la más cercana a México;
   `us-east-1` es la más barata. Si la región no ofrece `t4g`, usa `TIPO=t3.micro`
   (el zip trae también el binario x86_64 y la plantilla elige la imagen según
   el tipo).

## Desplegar

```
REGION=mx-central-1 CIDR=0.0.0.0/0 CLAVE=guacamole aws/desplegar.sh crear
```

Qué hace, en orden: crea un bucket S3 privado (`ahuacaty-servidor-<cuenta>-<región>`,
con *Block Public Access*) y sube el zip; guarda la clave de la sala cifrada en
SSM Parameter Store (`/ahuacaty/clave`, SecureString); despliega la pila
`ahuacaty-servidor`; espera a que la instancia pase las comprobaciones (1-3 min)
y muestra la dirección (`IP:7777`). Esa dirección y la clave son lo que escriben
tus amigos en *Multijugador en línea → Servidor*.

**La decisión de `CIDR`.** Es quién puede llegar al puerto del juego y no tiene
valor por defecto a propósito:

- `0.0.0.0/0`: cualquier máquina de internet puede hablar con el puerto UDP
  7777. Es lo normal para jugar con amigos cuyas IP cambian; lo único que impide
  que entre un desconocido es la clave de la sala (y la versión del protocolo).
  Nada más queda expuesto: ni SSH ni ningún otro puerto.
- `x.x.x.x/32`: solo esa IP pública (la de tu casa, por ejemplo). Para varias,
  añade reglas al grupo de seguridad en la consola de EC2.

Sin `CLAVE` (y sin el parámetro ya creado), el servidor arranca **sin clave** y
el script lo avisa: cualquiera que llegue al puerto puede jugar.

## Administrar

```
aws/desplegar.sh estado      # IP, estado de la instancia, últimas líneas del registro
aws/desplegar.sh parar       # apagar cuando no se juega (deja de cobrar el cómputo)
aws/desplegar.sh arrancar    # encender; misma IP, listo en ~30 s
aws/desplegar.sh actualizar  # subir un zip nuevo (y clave nueva si se da) y reiniciar el servicio
aws/desplegar.sh consola     # terminal en la instancia (SSM); dentro:
                             #   sudo journalctl -u ahuacaty-servidor -f
aws/desplegar.sh borrar      # eliminar todo (pila, bucket, clave)
```

Para cambiar la clave: `CLAVE=nueva aws/desplegar.sh actualizar` (guarda el
parámetro nuevo, la instancia lo relee y el servicio se reinicia).
Las variables `PERFIL`, `REGION`, `PILA`, `BUCKET`, `TIPO` y `PUERTO` valen para
todas las acciones.

## Costos (aprox., precios públicos 2026, sin impuestos)

| Concepto | Encendido 24 h | Parado |
|---|---|---|
| `t4g.micro` (2 vCPU, 1 GB) | ~6-7 USD/mes (us-east-1 ~0,0084 USD/h; mx-central-1 algo más) | 0 |
| IP pública fija | ~3,6 USD/mes (0,005 USD/h; AWS la cobra aunque la instancia esté parada) | ~3,6 |
| Disco gp3 8 GB | ~0,7 USD/mes | ~0,7 |
| S3 (55 MB) y SSM | centavos | centavos |

Jugando solo algunas tardes y parando la instancia el resto del tiempo, sale a
unos 4-5 USD al mes; `borrar` lo deja en cero. Una `t4g.micro` sobra: el
servidor no simula nada, solo reenvía posiciones (unos 20 paquetes/s por
jugador) y usa ~150 MB de memoria.

## Seguridad, en corto

- Entrada: solo UDP 7777 desde `CIDR`. Salida: libre (S3, SSM, actualizaciones).
- Sin SSH ni puerto 22; la consola va por SSM con las credenciales de tu cuenta.
- IMDSv2 obligatorio, disco cifrado, bucket privado, rol con permisos solo para
  leer el zip y el parámetro de la clave.
- La clave de la sala nunca está en la plantilla ni en el user-data: la lee la
  instancia al arrancar desde Parameter Store y la deja en `/etc/ahuacaty/entorno`
  (legible solo por root y el servicio).
- El proceso corre como usuario del sistema sin shell, con `ProtectSystem=strict`,
  `NoNewPrivileges` y sin dispositivos.
- Lo que un jugador puede hacer en el servidor es lo que permite el protocolo
  del juego (`escenas/red.gd`): registrarse con nombre (saneado, 16 caracteres),
  elegir nivel si es anfitrión, mandar su posición. El servidor no ejecuta nada
  que venga del cliente.

## Si algo falla

- La pila termina en `ROLLBACK`: mira *Eventos* de la pila en la consola de
  CloudFormation. Causas típicas: la cuenta no tiene VPC por defecto (crea una
  en VPC → *Create default VPC*) o la región no ofrece el tipo de instancia.
- La instancia está `running` pero nadie puede entrar: `aws/desplegar.sh estado`
  enseña el registro. Si el zip no se descargó, el detalle está en
  `/var/log/ahuacaty-instalacion.log` (desde `consola`).
- Comprobar desde casa sin abrir el juego:
  `godot --headless --path . res://capturas/probar_servidor.tscn -- servidor=IP:7777 clave=...`
