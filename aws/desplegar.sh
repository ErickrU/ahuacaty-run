#!/bin/zsh
# Despliega y administra el servidor dedicado de Ahuacaty Run en AWS con la
# plantilla aws/servidor.yaml. Necesita la AWS CLI v2 con credenciales de TU
# cuenta (aws login / aws configure) y, para «consola», el session-manager-plugin.
#
#   CIDR=0.0.0.0/0 CLAVE=guacamole aws/desplegar.sh crear   # bucket + zip + pila; muestra la IP
#   aws/desplegar.sh estado        # IP, estado de la instancia y últimas líneas del registro
#   aws/desplegar.sh parar         # apaga la instancia (deja de cobrar el cómputo)
#   aws/desplegar.sh arrancar      # la vuelve a encender (misma IP)
#   aws/desplegar.sh actualizar    # sube un zip nuevo (y CLAVE nueva si se da) y reinicia el servicio
#   aws/desplegar.sh consola       # terminal en la instancia por SSM (sin SSH)
#   aws/desplegar.sh borrar        # elimina la pila, el bucket y la clave
#
# Variables (todas opcionales salvo CIDR en «crear»):
#   PERFIL   perfil de la AWS CLI (por defecto el de la CLI)
#   REGION   región (por defecto la del perfil; mx-central-1 es la más cercana a México)
#   PILA     nombre de la pila (ahuacaty-servidor)
#   BUCKET   bucket privado para el zip (ahuacaty-servidor-<cuenta>-<región>)
#   CIDR     quién puede llegar al puerto del juego. 0.0.0.0/0 = cualquiera en internet;
#            la clave de la sala es lo único que impide entrar. Sin valor por defecto.
#   CLAVE    clave de la sala; se guarda cifrada en SSM (/ahuacaty/clave), nunca en la pila
#   TIPO     tipo de instancia (t4g.micro). Si la región no tiene t4g: t3.micro
#   PUERTO   puerto UDP (7777)
set -euo pipefail
cd "$(dirname "$0")/.."
RAIZ="$(pwd)"
ZIP="$RAIZ/exportado/ahuacaty-servidor.zip"
PILA="${PILA:-ahuacaty-servidor}"
TIPO="${TIPO:-t4g.micro}"
PUERTO="${PUERTO:-7777}"
PARAMETRO_CLAVE="/ahuacaty/clave"
AWS=(aws)
[[ -n "${PERFIL:-}" ]] && AWS+=(--profile "$PERFIL")
[[ -n "${REGION:-}" ]] && AWS+=(--region "$REGION")

accion="${1:-}"
[[ -n "$accion" ]] || { sed -n '2,24p' "$0"; exit 1; }

echo "== Cuenta"
IDENTIDAD=$("${AWS[@]}" sts get-caller-identity --output json) || { echo "Sin credenciales: ejecuta «aws login» o «aws configure» primero."; exit 1; }
CUENTA=$(echo "$IDENTIDAD" | python3 -c 'import json,sys; print(json.load(sys.stdin)["Account"])')
REGION_ACTUAL="${REGION:-$("${AWS[@]}" configure get region 2>/dev/null || true)}"
[[ -n "$REGION_ACTUAL" ]] || { echo "No hay región: pon REGION=mx-central-1 (o la que quieras)."; exit 1; }
echo "   cuenta $CUENTA · región $REGION_ACTUAL · perfil ${PERFIL:-(por defecto)}"
echo "$IDENTIDAD" | grep -o '"Arn": *"[^"]*"'
BUCKET="${BUCKET:-ahuacaty-servidor-$CUENTA-$REGION_ACTUAL}"

instancia() { "${AWS[@]}" cloudformation describe-stacks --stack-name "$PILA" --query "Stacks[0].Outputs[?OutputKey=='InstanciaId'].OutputValue" --output text; }
direccion() { "${AWS[@]}" cloudformation describe-stacks --stack-name "$PILA" --query "Stacks[0].Outputs[?OutputKey=='DireccionServidor'].OutputValue" --output text; }
estado_instancia() { "${AWS[@]}" ec2 describe-instances --instance-ids "$1" --query 'Reservations[0].Instances[0].State.Name' --output text; }

subir_zip() {
  [[ -f "$ZIP" ]] || { echo "No existe $ZIP: ejecuta primero herramientas/exportar.sh servidor"; exit 1; }
  if ! "${AWS[@]}" s3api head-bucket --bucket "$BUCKET" 2> /dev/null; then
    echo "== Creando el bucket privado $BUCKET"
    if [[ "$REGION_ACTUAL" == "us-east-1" ]]; then
      "${AWS[@]}" s3api create-bucket --bucket "$BUCKET" > /dev/null
    else
      "${AWS[@]}" s3api create-bucket --bucket "$BUCKET" --create-bucket-configuration LocationConstraint="$REGION_ACTUAL" > /dev/null
    fi
    "${AWS[@]}" s3api put-public-access-block --bucket "$BUCKET" --public-access-block-configuration \
      BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true
  fi
  echo "== Subiendo $(du -h "$ZIP" | cut -f1) a s3://$BUCKET/ahuacaty-servidor.zip"
  "${AWS[@]}" s3 cp "$ZIP" "s3://$BUCKET/ahuacaty-servidor.zip" --only-show-errors
}

guardar_clave() {
  if [[ -n "${CLAVE:-}" ]]; then
    echo "== Guardando la clave de la sala cifrada en SSM ($PARAMETRO_CLAVE)"
    "${AWS[@]}" ssm put-parameter --name "$PARAMETRO_CLAVE" --type SecureString --value "$CLAVE" --overwrite > /dev/null
  elif ! "${AWS[@]}" ssm get-parameter --name "$PARAMETRO_CLAVE" > /dev/null 2>&1; then
    echo "AVISO: sin CLAVE y sin parámetro $PARAMETRO_CLAVE: el servidor arrancará SIN clave de sala."
    echo "       Cualquiera que llegue al puerto podrá jugar. Pon CLAVE=... si no quieres eso."
  fi
}

case "$accion" in
  crear)
    [[ -n "${CIDR:-}" ]] || {
      echo "Falta CIDR. Decide quién puede llegar al puerto UDP $PUERTO del servidor:"
      echo "  CIDR=0.0.0.0/0      cualquiera en internet (lo normal para jugar con amigos; la clave de la sala filtra)"
      echo "  CIDR=x.x.x.x/32     solo esa IP pública (una por pila; para varias, edita el grupo de seguridad)"
      exit 1
    }
    if [[ "$("${AWS[@]}" ec2 describe-instance-type-offerings --location-type region --filters Name=instance-type,Values="$TIPO" --query 'length(InstanceTypeOfferings)' --output text)" == "0" ]]; then
      echo "La región $REGION_ACTUAL no ofrece $TIPO. Prueba TIPO=t3.micro (x86_64) o cambia REGION."; exit 1
    fi
    subir_zip
    guardar_clave
    echo "== Desplegando la pila $PILA ($TIPO, UDP $PUERTO abierto a $CIDR)"
    "${AWS[@]}" cloudformation deploy --stack-name "$PILA" --template-file "$RAIZ/aws/servidor.yaml" \
      --capabilities CAPABILITY_IAM --no-fail-on-empty-changeset \
      --parameter-overrides BucketBinario="$BUCKET" CidrPermitido="$CIDR" TipoInstancia="$TIPO" Puerto="$PUERTO" ParametroClave="$PARAMETRO_CLAVE"
    ID=$(instancia)
    echo "== Esperando a que la instancia pase las comprobaciones (1-3 min)"
    "${AWS[@]}" ec2 wait instance-status-ok --instance-ids "$ID"
    echo
    echo "Servidor listo. En el juego: Multijugador en línea → Servidor: $(direccion)"
    echo "Comparte esa dirección y la clave de la sala con tus amigos."
    echo "Cuando no jueguen: aws/desplegar.sh parar (la IP se conserva)."
    ;;
  estado)
    ID=$(instancia)
    echo "Dirección: $(direccion) · instancia $ID: $(estado_instancia "$ID")"
    echo "== Últimas líneas del registro (vía SSM)"
    CMD=$("${AWS[@]}" ssm send-command --instance-ids "$ID" --document-name AWS-RunShellScript \
      --parameters 'commands=["systemctl --no-pager --lines=0 status ahuacaty-servidor | head -5","journalctl -u ahuacaty-servidor --no-pager -n 25 -o cat"]' \
      --query Command.CommandId --output text)
    sleep 3
    "${AWS[@]}" ssm get-command-invocation --command-id "$CMD" --instance-id "$ID" --query StandardOutputContent --output text
    ;;
  parar)
    ID=$(instancia); "${AWS[@]}" ec2 stop-instances --instance-ids "$ID" > /dev/null
    echo "Parando $ID. La IP fija se conserva (AWS la cobra aunque esté parada, ~0,005 USD/h)."
    ;;
  arrancar)
    ID=$(instancia); "${AWS[@]}" ec2 start-instances --instance-ids "$ID" > /dev/null
    "${AWS[@]}" ec2 wait instance-running --instance-ids "$ID"
    echo "Arrancada. Dirección: $(direccion) (el servicio tarda ~30 s en estar listo)."
    ;;
  actualizar)
    subir_zip
    guardar_clave
    ID=$(instancia)
    echo "== Reinstalando el binario (y releyendo la clave) en $ID"
    REMOTO=$(cat <<'EOF'
set -e
case "$(uname -m)" in aarch64) BIN=arm64 ;; *) BIN=x86_64 ;; esac
aws s3 cp "s3://__BUCKET__/ahuacaty-servidor.zip" /tmp/servidor.zip --region __REGION__
rm -rf /tmp/servidor && unzip -o -q /tmp/servidor.zip -d /tmp/servidor
install -m 755 "/tmp/servidor/servidor/ahuacaty-servidor.$BIN" /opt/ahuacaty/ahuacaty-servidor
install -m 644 /tmp/servidor/servidor/ahuacaty-servidor.service /etc/systemd/system/
rm -rf /tmp/servidor /tmp/servidor.zip
if CLAVE=$(aws ssm get-parameter --name __PARAMETRO__ --with-decryption --query Parameter.Value --output text --region __REGION__ 2> /dev/null); then
  sed -i '/^AHUACATY_CLAVE=/d' /etc/ahuacaty/entorno
  echo "AHUACATY_CLAVE=$CLAVE" >> /etc/ahuacaty/entorno
fi
systemctl daemon-reload
systemctl restart ahuacaty-servidor
sleep 2
systemctl --no-pager status ahuacaty-servidor | head -5
EOF
)
    REMOTO="${REMOTO//__BUCKET__/$BUCKET}"
    REMOTO="${REMOTO//__REGION__/$REGION_ACTUAL}"
    REMOTO="${REMOTO//__PARAMETRO__/$PARAMETRO_CLAVE}"
    PARAMETROS=$(python3 -c 'import json,sys; print(json.dumps({"commands": sys.stdin.read().splitlines()}))' <<< "$REMOTO")
    CMD=$("${AWS[@]}" ssm send-command --instance-ids "$ID" --document-name AWS-RunShellScript \
      --parameters "$PARAMETROS" --query Command.CommandId --output text)
    sleep 8
    "${AWS[@]}" ssm get-command-invocation --command-id "$CMD" --instance-id "$ID" --query '[Status,StandardOutputContent,StandardErrorContent]' --output text
    ;;
  consola)
    ID=$(instancia)
    echo "Dentro: sudo journalctl -u ahuacaty-servidor -f   (salir: exit)"
    "${AWS[@]}" ssm start-session --target "$ID"
    ;;
  borrar)
    echo "Se eliminará la pila $PILA (instancia, IP, permisos), el bucket $BUCKET y la clave $PARAMETRO_CLAVE."
    read -r "resp?¿Seguro? (escribe si): "
    [[ "$resp" == "si" ]] || { echo "Cancelado."; exit 0; }
    "${AWS[@]}" cloudformation delete-stack --stack-name "$PILA"
    "${AWS[@]}" cloudformation wait stack-delete-complete --stack-name "$PILA"
    "${AWS[@]}" s3 rm "s3://$BUCKET" --recursive --only-show-errors || true
    "${AWS[@]}" s3api delete-bucket --bucket "$BUCKET" || true
    "${AWS[@]}" ssm delete-parameter --name "$PARAMETRO_CLAVE" || true
    echo "Listo: no queda nada cobrando."
    ;;
  *) echo "Acción desconocida: $accion"; sed -n '5,12p' "$0"; exit 1 ;;
esac
