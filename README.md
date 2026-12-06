# Gateway de LLM con LiteLLM

Proxy LiteLLM con Postgres, llaves virtuales por usuario, presupuestos y límites de uso.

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
