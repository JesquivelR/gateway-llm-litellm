# Gateway de LLM con LiteLLM

Proxy LiteLLM con Postgres, llaves virtuales por usuario, presupuestos y límites de uso.

## Arquitectura

```
cliente (llave virtual)
        |
        v
  127.0.0.1:4000  -->  LiteLLM proxy  -->  proveedor de modelos (API externa)
                             |
                             v
                   127.0.0.1:5432  Postgres
                   (llaves, usuarios y gasto)
```

- **LiteLLM** expone una API compatible con OpenAI. Los clientes usan llaves virtuales y nunca ven la llave del proveedor.
- **Postgres** guarda las llaves virtuales, los usuarios y el gasto acumulado. El proxy espera a que la base esté sana antes de arrancar.
- **Configuración**: los modelos se declaran en `config/litellm.yaml` y todos los secretos salen de variables de entorno (`.env`, a partir de `.env.example`).

## Puesta en marcha

```bash
cp .env.example .env
# Edita .env: cambia todos los valores de ejemplo por secretos propios
docker compose up -d
curl http://127.0.0.1:4000/health/liveliness
```

## Advertencias de seguridad

- **Llaves**: `LITELLM_MASTER_KEY` da control total del gateway. Úsala solo para administrar y reparte llaves virtuales a los clientes. `LITELLM_SALT_KEY` cifra las credenciales guardadas en la base y no se debe cambiar después de crear datos, porque se pierden.
- **Secretos**: `.env` está ignorado por git. No subas llaves reales, ni siquiera en un commit que luego se borre. Rota cualquier llave que se haya publicado por error.
- **Red**: los puertos de LiteLLM y Postgres solo escuchan en `127.0.0.1`. Para exponer el gateway, ponlo detrás de un proxy inverso con TLS y no publiques nunca el puerto de Postgres.
- **Presupuestos**: define siempre `max_budget` y límites por llave; sin ellos una llave filtrada puede agotar la cuota del proveedor.
- **Imágenes**: las versiones están fijadas en `docker-compose.yml`. Súbelas de forma deliberada cuando el escaneo de Trivy reporte vulnerabilidades con corrección.
- **Entorno de ejemplo**: este repositorio es una demostración; antes de usarlo con datos reales revisa autenticación, respaldos de la base y retención de registros.

## Llaves virtuales por usuario

Con el gateway levantado, `scripts/crear-llave.sh` crea una llave virtual con presupuesto mensual y límites de solicitudes y tokens por minuto. Necesita `curl` y `jq`, y lee `LITELLM_MASTER_KEY` del entorno o del archivo `.env`.

```bash
# usuario, presupuesto en USD, solicitudes por minuto, tokens por minuto, modelo
scripts/crear-llave.sh ana 5 30 20000 gpt-demo
```

La llave solo puede usar el modelo indicado. Al agotar el presupuesto (`max_budget`, renovado cada 30 días) o superar `rpm_limit` y `tpm_limit`, el gateway responde con error 429 sin llamar al proveedor. El identificador `user_id` agrupa el gasto de todas las llaves de una misma persona.

## Consultar el gasto por usuario

`scripts/consultar-gasto.sh` lee el gasto acumulado desde la API de administración. Usa la misma `LITELLM_MASTER_KEY` y también necesita `curl` y `jq`.

```bash
# Todos los usuarios, del que más gasta al que menos
scripts/consultar-gasto.sh

# Un usuario con el gasto de cada una de sus llaves
scripts/consultar-gasto.sh ana
```

Con un usuario, la salida incluye el gasto total en USD y, por cada llave, su alias, su gasto y su presupuesto. Sirve para decidir cuándo subir un presupuesto o revocar una llave antes de que llegue al límite.

## Integración continua

El workflow `.github/workflows/ci.yml` corre en cada pull request y en `main`:

- **Validar compose y scripts**: copia `.env.example` a `.env`, ejecuta `docker compose config`, revisa el YAML con yamllint y los scripts con `bash -n` y shellcheck.
- **Trivy (configuración)**: busca errores de configuración y secretos en el repositorio, y falla con hallazgos HIGH o CRITICAL.
- **Trivy (imágenes)**: escanea las dos imágenes del compose (Postgres y LiteLLM) y falla con vulnerabilidades HIGH o CRITICAL que ya tengan corrección. Al subir la versión de una imagen en `docker-compose.yml`, hay que actualizar también la lista de la matriz del workflow.

Las acciones están fijadas por SHA de commit.
