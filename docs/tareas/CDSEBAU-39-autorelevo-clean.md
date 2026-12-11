# CDSEBAU-39 — rama limpia para Gitleaks (micrositio autorelevo)

**Fecha:** 2026-10-26 · Repo corporativo `Mexico-IT/Micrositio-Autorelevo` (solo accesible desde la VDI).

## Problema
PR #5 (`CDSEBAU-39-autorelevo-3` → `dev`, 37 commits) bloqueado por Gitleaks: 23 hallazgos en el **historial** (la punta ya estaba limpia).

## Solución
- Rama `CDSEBAU-39-autorelevo-clean` desde `origin/dev` + `merge --squash` de `-3` → 1 commit.
- Fuera del repo: `.chubb-ui-mcp-cache/`; `.gitignore` con `.bmad-core/`, `.prodigy/`, `.chubb-ui-mcp-cache/`, `environment.local.ts`.
- `CLAUDE.md:105` → `k2PortalPassword: process.env.K2_PORTAL_PASSWORD`.
- PR #6 abierto. Queda 1 hallazgo `xml-password` (falso positivo: `deploy/server.js:97`, `k2Password` viene de Secret Manager) → `/whitelist`.

## Aprendizajes
- Gitleaks del servidor usa reglas corporativas (`xml-password`) que el gitleaks local no trae: local limpio ≠ servidor limpio.
- El hook de push está en warn-only; el bloqueo real es el comentario del bot en el PR.
- `stash -u` no guarda archivos ignorados; si `dev` no los versiona, respaldarlos fuera del repo antes del `switch`.

## Pendientes
- Aprobación de whitelist por DevSecOps (Jira).
- Cerrar PR #5 (avisar a Donovan/Hector) y borrar rama remota `-3` tras merge.
- Rotar credenciales expuestas en el historial de `-3`.
- En la VDI: `git switch CDSEBAU-39-autorelevo-3` + `git stash pop` (stash@{0}).

Script de referencia: `datos/CDSEBAU-39/rama-limpia-gitleaks.sh`.

## BUG-9A55E506 — Envío sin documentación (SIT, Alta)
- Causa: en `captura-info.component.ts` el botón «Enviar solicitud» solo se deshabilitaba con `loading()`; `onSubmit` no validaba documentos.
- Fix (micrositio-autorelevo-real, rama dev, sin commit): getter `documentosCompletos` (todos los documentos con `estado === 'subido'`), deshabilita el botón y `onSubmit` corta con mensaje.
- Verificado local 2026-11-05 (Playwright, rama verify/bug-9a55e506 = dev + shims infra/local-v2, motivo pérdida total): sin documentos → botón deshabilitado; 2/3 → deshabilitado; 3/3 → habilitado; quitar uno → deshabilitado. No se probó el envío real a K2 (sesión simulada, sin OTP).

## BUG-08E2E353 — «K2 no generó hash_id» al enviar con documentos (SIT, Media)
- Logs morfeo-test: el micrositio SIT reenvía /k2portal al K2 de **dev** (servicio 648, póliza CE|50001692, siniestro MA26G001851). `POST /servicios/648/enviar` 200 y `GET /tickets/648` 200 a las 20:12, 20:22 y 20:53 UTC.
- BD dev: el 648 sí tiene hash_id en sus documentos.
- Causa: en dev `default` el 100% del tráfico va a la versión `test-maps` (hector.barcenas1, 2026-10-26, revisión 7e469722, que no está en el clon local). Su `serialize_servicio` no incluye `"hash_id"` en `DocumentosValidacion`, así que el micrositio nunca recibe el hash.
- Código correcto: rama CDSEBAU-57-CDSPLAT-Micrositio-Autorelevo-v2 (commit 2325fcdc agrega `"hash_id": doc.hash_id`). Solución: desplegar el backend con ese cambio, o mover el tráfico a una versión que lo tenga. No es cambio del micrositio.

## Descarga de la boleta (voucher) en PDF — análisis 2026-12-08
- Rama de Donovan `CDSEBAU-39/Agregado_PDF_intento_2` (a9f9514): solo toca `boleta-informativa.component.ts` y `package.json` (`html2canvas` + `jspdf`). Hace una captura del DOM de la pantalla `/solicitud/boleta`, no tiene diseño propio y no está probada. **No se usará.**
- Contenido de la pantalla (`features/confirmacion/boleta-informativa`): encabezado «Proceso completado / Boleta informativa / Folio #». **Datos del asegurado**: nombre, teléfono, email, estado, municipio y CP. **Vehículo asignado**: marca y modelo, año/color, fecha y hora de entrega, sucursal, categoría, días, fecha y hora de devolución. **Próximos pasos**: 3 pasos fijos y la lista de documentos (INE, tarjeta, licencia, número de reservación).
- Origen: el signal `boleta` solo vive en memoria del front (`seleccion-vehiculo.component.ts` lo arma tras `crearReservacion` de AVASA). A K2 se manda un subconjunto con `PUT /tickets/<id>` (`guardarReservacion`).
- **Datos que no se guardan en K2** (`boleta_informativa` y `vehiculos_asignados`): año y color del vehículo; fecha y hora de devolución (solo `total_dias_journey` y `fecha_entrega_vehiculo`); hora de entrega por separado; nombre de la sucursal. Además, si `ticketId` es NaN, la boleta no se persiste.
- Opción backend: utilidad con reportlab siguiendo el patrón de `ReimbursementsClaimMakerUtils.make_claim`, con un endpoint `GET .../tickets/<id>/voucher`. No usar `ix/tools/utils/pdf.py`: tiene el import de pisa comentado.
- Corrección: la hora de entrega sí se guarda (`fecha_entrega_vehiculo` es DateTime con fecha y hora), y la devolución se puede calcular como entrega + `total_dias_journey` (el front usa la misma hora). Año y color son de relleno en `avasa-api.service.ts:276` (año actual y cadena vacía), así que no se guardan y se quitan del voucher. Lo que sí falta es la sucursal.
- Propuesta: agregar columnas a `boleta_informativa` (`fecha_devolucion_vehiculo`, `sucursal_entrega_id`, `sucursal_entrega_nombre`, `sucursal_entrega_direccion`), todas nullable, con migración alembic. No crear tabla nueva mientras la boleta sea 1:1 con la reservación.

### Reanálisis contra las API (2026-12-08)
- **Requerimiento** (chat DEV Micrositio, Jeffrey y Donovan): «descargar en PDF el voucher de la reservación creada». No hay más especificación; el contenido base es la pantalla de la boleta.
- **K2 `PUT /tickets/<id>`**: `_update_boleta_informativa` solo aplica `motivo_*` y `estado_entrega_id`/`municipio_entrega_id`, y después `Constants.FIELDS_TO_UPDATE` (`definitions.py`), que es una lista blanca. Cualquier campo nuevo se ignora en silencio si no está en esa lista.
- **K2 `GET /tickets/<id>`**: `serialize_servicio` regresa solo los campos activos en `api/utils/related_models.py["BoletaInformativa"]`. Los campos nuevos tienen que agregarse ahí.
- **AVASA `POST /reservation`** (respuesta): `reservationNumber`, `confirmationNumber`, `charges.total`, `vehicle{brand, model, code, picture, doors, seats, name}`. No trae sucursal ni fechas; esas las pone el front.
- **AVASA `GET /reservation?reservationNumber=`** (`consultarReservacion`, ya lo usa `estado-solicitud`): `pickupDateTime`, `returnDateTime`, `pickupLocation{name, address, city, phone}`, `vehicle`, `customer`, `charges`. Trae todo lo del voucher, pero lo consume el front a través del proxy `/avasa` de `deploy/server.js` (la API key está en el secret del micrositio). K2 no tiene cliente de AVASA (solo el layout del importador).
- **Front**: el `PUT` que arma `mapearPayloadReservacionAK2` no manda la sucursal ni la devolución, aunque `K2ReservacionPayload` ya las trae.
- **SQL**: `datos/CDSEBAU-39/voucher-boleta-columnas.sql`, con 5 columnas nullable en `boleta_informativa` y su rollback. No se ha corrido: el proxy de dev estaba abajo.
- **Cambios de código previstos**: back (modelo, `FIELDS_TO_UPDATE`, `related_models`, utilidad reportlab y endpoint del voucher); front (`mapearPayloadReservacionAK2` y el botón de descarga).

### PDF v2 (PR #46 + fixes) — 2026-12-08
- El PR #45 (a9f9514) se mergeó a dev corporativo (637a5ba) sin `package-lock.json`. El PR #46 de Donovan (`CDSEBAU-39/Cambio_vistas_descargar_pdf`) mueve el botón a `solicitud-aprobada` y `estado-solicitud`, pero con la lógica duplicada.
- Fixes (`datos/CDSEBAU-39/pdf-v2-fixes.patch`, rama VDI `CDSEBAU-39/fix-pdf-v2`, commit fa48ec0): `core/utils/pdf-captura.ts` compartido con `import()` dinámico (html2canvas y jspdf quedan en chunks lazy); `catch` con mensaje al usuario; sin la raya del color vacío; en estado, la captura cubre solo vehículo y asegurado, sin «Año / Color» ni «Placas»; `puedeDescargarPdf` ya no compara contra `'—'`; el lock va incluido. Build OK en la VDI.
- El hunk de la grilla en `estado-solicitud` no aplicó en la VDI (probablemente CRLF o la raya); se aplicó a mano.

## 2026-12-10 — Reservación AVASA con código de oficina Hertz

- `new-rates` trae por tarifa `pick_location: null` y `return_location: 'None'` (texto); el id real viene en la raíz (`res.pick_location.id`).
- `locations` ignora `brands`; se filtra en front con `thermeon_codes[marca]`.
- En staging `oag_code` == `id` (ej. `1340286540`) y `reservation/` responde "location does not exists". Lo que acepta es `thermeon_codes.hertz` (ej. `MTY50`) → `Sucursal.avasaOfficeCode`.
- Patches: `datos/avasa-solo-hertz/{avasa-ubicacion-hertz,avasa-reservacion-oag}.patch`. VDI: rama `CDSEBAU-39-avasa-reservation`.
- Validado en dev: reservación `0FLNTK` creada (200). El PUT a K2 dio 400 porque el ticket 717 ya estaba Cancelado (sesión vieja), no por el fix.
- Por qué cambió (para AVASA): `docs/tareas/CDSEBAU-39-avasa-cambio-api.md`.

## 2026-12-10 — Login del micrositio en dev caído (403 de Chubb)

- `POST /api/autorelevo/auth/login` responde 503 y `POST /api/v2/wa/validate_remaining_assists` responde 502 en la versión `micrositio-autorelevo` de `default` (morfeo-dev), que tiene el 100 % del tráfico.
- Causa: `ChubbPolicy.get_token` recibe 403 "Access Denied" (página HTML del WAF/CDN de Chubb, no un JSON de la API) en los dos caminos:
  - primario: `sit.latam.studiogateway.chubb.com/enterprise.operations.authorization`
  - fallback: `sit-chubbnetlogin.chubblatinamerica.com/SecurityProxy/v1/core/Authenticate`
- Primer 403: 2026-12-10 01:06 UTC. También pega en otras versiones (`blip`, `algoritmo-seguimiento-manual`), así que no es del deploy del micrositio: el bloqueo está del lado de Chubb (IP de salida de App Engine o regla del WAF).
- Pendiente: escalar a Chubb (infra/seguridad) con la URL, la hora y el Reference # del error.
