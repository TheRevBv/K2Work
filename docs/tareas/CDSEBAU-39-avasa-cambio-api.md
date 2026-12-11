# CDSEBAU-39 — Por qué cambiamos la integración con AVASA

Fecha: 2026-12-10

## Resumen

La lógica del micrositio de autorelevo para leer sucursales y crear reservaciones en AVASA no cambió entre el 5 de noviembre y el 9 de diciembre de 2026. En ese periodo la reservación funcionaba. Lo que cambió fue el contenido de las respuestas de la API de AVASA en staging. Por eso tuvimos que ajustar el micrositio el 9 y el 10 de diciembre.

## Cómo funcionaba antes

Archivo: `autorelevo/src/app/core/services/avasa-api.service.ts`. Su lógica está igual desde el commit `4db17b4` del 2026-11-05 hasta el `24f9b8f` del 2026-12-04.

1. `GET /locations` → cada sucursal se mapeaba con `id = loc.oag_code`.
2. `GET /new-rates` → la sucursal de entrega y la de devolución se leían de cada tarifa (`rate.pickup_location`, `rate.return_location` y sus variantes).
3. `POST /reservation/` → `pickLocation` y `returnLocation` recibían el `oag_code` de la sucursal, o la ubicación que venía en la tarifa.

Esto supone que `oag_code` es el código de oficina que acepta la reservación.

## Lo que AVASA responde ahora (staging, 2026-12-10)

| Endpoint | Lo que esperábamos | Lo que responde |
|---|---|---|
| `GET /locations` | `oag_code` = código de oficina | `oag_code` es igual al `id` numérico (ej. `1340286540`); el código de oficina viene en `thermeon_codes.hertz` (ej. `MTY50`) |
| `GET /locations?brands=Hertz` | solo sucursales Hertz | ignora `brands` y devuelve todas las sucursales |
| `GET /new-rates` | ubicación en cada tarifa | por tarifa `pick_location: null` y `return_location: "None"` (como texto); la ubicación solo viene en la raíz (`pick_location.id`) |
| `POST /reservation/` con `oag_code` | 200 | 400 `"location does not exists"` |
| `POST /reservation/` con `MTY50` | — | 200 (reservación `0FLNTK`) |

Probado con la colección Bruno `bruno/` (flujo AVASA: sucursales → new-rates Hertz → reservación).

## Cambios que hicimos para adaptarnos

| Commit | Fecha | Cambio |
|---|---|---|
| `4df7d41` | 12-09 | Se usan solo tarifas de la marca Hertz (enum `AvasaMarca`) |
| `2907a2d` | 12-10 | Las sucursales se filtran en el front por `thermeon_codes.hertz`; la ubicación sale de la raíz de `new-rates` |
| `31e9124` | 12-10 | La reservación se manda con `Sucursal.avasaOfficeCode` (`thermeon_codes.hertz`) |

Patches para la VDI: `datos/avasa-solo-hertz/*.patch`.

## Preguntas para AVASA

1. ¿Cambió la semántica de `oag_code` en `/locations`? ¿Cuándo, y si también aplica en producción?
2. ¿Cuál es el identificador oficial de sucursal para `POST /reservation/`: `thermeon_codes.<marca>`, `oag_code` o `id`?
3. ¿El filtro `brands` de `/locations` está soportado?
4. ¿Por qué las tarifas de `new-rates` traen `pick_location: null` y `return_location: "None"`?

## Pendiente de evidencia

- Reservaciones guardadas por día en dev (`boleta_informativa`, noviembre–diciembre), para marcar la fecha del último éxito con el código anterior. No se pudo consultar: el proxy de dev estaba abajo.
