# cdsebau-6-no-concesionados: código de la versión `blip`

Antecedentes: [feat-collision-no-concesionados](feat-collision-no-concesionados.md).

## Origen (3-dic-2026)
- App Engine `morfeo-dev-321917`, servicio `default`, versión `blip`, desplegada el 2-dic 20:14 CST, 0 % de tráfico.
- Commit corporativo según `source-context.json`: `cd348da2cc28c41c4769f875b04b4e1472349ed5` (no existe en el espejo personal).
- 2131 archivos bajados desde `deployment.files`, todos con SHA1 verificado.
- Rama `cdsebau-6-no-concesionados` en K2-Full-Portal, creada desde `origin/dev` (`baed8908`). Cambios sin commit.

## Qué se pasó a la rama (25 archivos de `apiserver/ix`)
- No concesionados: `apps/ahio`, `svc/assistanceticket.py`, `svc/assistance_case_crane.py`, `svc/assistance_case_questionnaire.py`, `whatsApp/services/collision.py`, `AutomaticClosingProcess.py`, `enums/assistance_service.py`, destinos Chubb en `assistancecases.py` y sus tests.
- Otros cambios que también trae `blip`: reconsulta de póliza por NumSerie (`chubb_policy.py`, `chub_manager_service.py`) y filtro por proveedor en `generatereport.py`.

## Qué no se pasó
- Autorelevo, importador, proxy del micrositio, `auth.py`, `baseconfig.py`, `string_helpers.py` y `requirements.txt`: `blip` no trae lo que ya está en `dev`.
- YAML de App Engine y `cron.yaml`.
- Migraciones `dispatch_*` y `tracking_position` (5 de alembic y 6 SQL): solo existen en `blip`.
- `static/`: compilado de Angular, ignorado por git. El bundle no incluye `admin/`.

## Pendiente
- `is_sinister_state_allowed` lee `allowed_sinister_states_ahio` de `catalog_equivalence`. Sin ese registro, ninguna colisión va a Qonect. No se encontró script que lo cree en el bundle; falta verificarlo en la BD.
- `get_armor_status_by_comments` trae un `print` de depuración.
