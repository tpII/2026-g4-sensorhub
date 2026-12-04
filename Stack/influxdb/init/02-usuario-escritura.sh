#!/bin/sh
# ==============================================================================
# SensorHub - Credencial de solo escritura para EMQX
#
# Corre en el arranque en frío, igual que 01-usuario-lectura.sh. Crea una
# credencial de compatibilidad v1 (INFLUXDB_WRITER_USERNAME / _PASSWORD) que solo
# puede escribir en el bucket. Se usa este tipo y no un token porque InfluxDB no
# permite fijar el valor de un token, y así se define todo desde .env. EMQX
# escribe con ella en el endpoint /write.
#
# Para aplicarlo sobre un volumen ya inicializado (sin borrar datos):
#   docker exec sensorhub_influxdb /docker-entrypoint-initdb.d/02-usuario-escritura.sh
# ==============================================================================
set -e

: "${INFLUXDB_WRITER_USERNAME:?Falta INFLUXDB_WRITER_USERNAME}"
: "${INFLUXDB_WRITER_PASSWORD:?Falta INFLUXDB_WRITER_PASSWORD}"

ORG="${DOCKER_INFLUXDB_INIT_ORG:?Falta DOCKER_INFLUXDB_INIT_ORG}"
BUCKET="${DOCKER_INFLUXDB_INIT_BUCKET:?Falta DOCKER_INFLUXDB_INIT_BUCKET}"
TOKEN="${DOCKER_INFLUXDB_INIT_ADMIN_TOKEN:?Falta DOCKER_INFLUXDB_INIT_ADMIN_TOKEN}"

if influx v1 auth list -t "$TOKEN" --org "$ORG" --username "$INFLUXDB_WRITER_USERNAME" >/dev/null 2>&1; then
    echo ">> [SensorHub Bootstrap] La credencial $INFLUXDB_WRITER_USERNAME ya existe, no se modifica."
    exit 0
fi

bucket_id=$(influx bucket list -t "$TOKEN" --org "$ORG" --name "$BUCKET" --hide-headers | awk 'NR==1 {print $1}')

echo ">> [SensorHub Bootstrap] Creando credencial de solo escritura $INFLUXDB_WRITER_USERNAME sobre el bucket $BUCKET..."
influx v1 auth create -t "$TOKEN" --org "$ORG" \
    --username "$INFLUXDB_WRITER_USERNAME" \
    --password "$INFLUXDB_WRITER_PASSWORD" \
    --write-bucket "$bucket_id" >/dev/null
echo ">> [SensorHub Bootstrap] Credencial $INFLUXDB_WRITER_USERNAME creada."
