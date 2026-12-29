# Matriz QA: WhatsApp Non Auto hogar (electricidad)

Rama local `feat/whatsapp-non-auto-hogar`, hasta `4d94a9ae`. Bruno: `datos/whatsapp-non-auto-hogar/bruno/`; el código de cada caso es el nombre del request.

**Condiciones previas** (`datos/whatsapp-non-auto-hogar/previos.sql`)
- [ ] Rama desplegada en dev y `apiserver/sql/assistance_questionnaire_response.sql` aplicado antes.
- [ ] `service_id_map` sin IDs repetidos.
- [x] Cuestionario de electricidad publicado y asignado, con los `code` `es_accesorio_o_aparato`, `hay_que_romper_pared_o_piso` y `lo_causo_algo_externo`, y opciones Sí y No.
- [ ] Pólizas de prueba S6 y Chubbnet en `~/.config/k2work/bruno/k2.env` (`HOGAR_*`).
- [ ] Plantillas de electricista activas (solo para los casos A).

"Local OK" indica que el request de Bruno pasó contra K2 local, con MySQL temporal y datos ficticios; falta repetirlo en dev.
"Simulada" indica que hay prueba automática sin BD, Chubb ni Blip. No sustituye la prueba en dev: el resultado sigue `pendiente`.

## Exclusiones

| # | Caso | Pasos / SQL | Esperado | Resultado | Evidencia |
|---|------|-------------|----------|-----------|-----------|
| E01 | Todo "No" | Bruno | `CONTINUE` | pendiente | Local OK 2026-12-29 |
| E02 | Es accesorio o aparato | Bruno | `AGENT` / `EXCLUDED` | pendiente | Local OK 2026-12-29 |
| E03 | Lo causó algo externo | Bruno | `AGENT` / `EXCLUDED` | pendiente | Local OK 2026-12-29 |
| E04 | Romper pared o piso | Bruno | `CONTINUE`; confirmar con UX | pendiente | Local OK 2026-12-29 |
| E05 | "Si" sin acento | Bruno | `AGENT` / `EXCLUDED` | pendiente | Local OK 2026-12-29 |
| E06 | Falta una respuesta | Bruno | HTTP 400 | pendiente | Local OK 2026-12-29 |
| E07 | Código desconocido | Bruno | HTTP 400 | pendiente | Local OK 2026-12-29 |
| E08 | Opción inválida | Bruno | HTTP 400 | pendiente | Local OK 2026-12-29 |
| E09 | Servicio desconocido | Bruno | HTTP 400 | pendiente | Local OK 2026-12-29 |
| E10 | Sin token | Bruno | HTTP 401 | pendiente | Local OK 2026-12-29 |
| E11 | Pregunta con regla oculta en el admin | Ocultarla, correr E01 y restaurarla | `AGENT` / `CONFIG_ERROR` | pendiente | Simulada |
| E12 | Sin cuestionario asignado | Quitar la asignación, correr E01 y restaurarla | `AGENT` / `CONFIG_ERROR` | pendiente | Simulada |

## Póliza

| # | Caso | Pasos / SQL | Esperado | Resultado | Evidencia |
|---|------|-------------|----------|-----------|-----------|
| P01 | S6 correcta | Bruno | `CONTINUE` | pendiente | Simulada |
| P02 | S6, CP incorrecto | Bruno | `RETRY` / `INVALID_DATA` | pendiente | Simulada |
| P03 | S6, nacimiento incorrecto | Bruno | `RETRY` / `INVALID_DATA` | pendiente | Simulada |
| P04 | Chubbnet correcta | Bruno | `CONTINUE` | pendiente | Simulada |
| P05 | Chubbnet, asegurado incorrecto | Bruno | `RETRY` / `INVALID_DATA` | pendiente | Simulada |
| P06 | Chubbnet, CP incorrecto | Bruno | `RETRY` / `INVALID_DATA` | pendiente | Simulada |
| P07 | Chubbnet, inciso 2 | Bruno | `RETRY` / `INVALID_DATA` | pendiente | Local OK 2026-12-29 |
| P08 | Tipo desconocido | Bruno | HTTP 400 | pendiente | Local OK 2026-12-29 |
| P09 | S6 sin nacimiento | Bruno | HTTP 400 | pendiente | Local OK 2026-12-29 |
| P10 | Póliza no vigente | P01 o P04 con una póliza cancelada | `AGENT` / `POLICY_NOT_ELIGIBLE`; si Chubb la rechaza al validar, `INVALID_DATA` | pendiente | Simulada |
| P11 | Póliza sin plan de hogar en K2 | P04 con esa póliza | `AGENT` / `POLICY_NOT_ELIGIBLE` | pendiente | Simulada |
| P12 | Chubb no responde | No forzar en dev | `RETRY` / `UPSTREAM_UNAVAILABLE` | pendiente | Simulada |

## Creación

| # | Caso | Pasos / SQL | Esperado | Resultado | Evidencia |
|---|------|-------------|----------|-----------|-----------|
| R01 | Sin cuestionario | Bruno | `code` 400, sin caso | pendiente | Local OK 2026-12-29 |
| R02 | Con exclusión | Bruno | `code` 400, `EXCLUDED`, sin caso | pendiente | Local OK 2026-12-29 |
| R03 | Domingo | Bruno | `code` 400, `SCHEDULE_NOT_ALLOWED`, sin caso | pendiente | Local OK 2026-12-29 |
| R04 | Sábado 18:01 | Bruno | Igual que R03 | pendiente | Local OK 2026-12-29 |
| R05 | Fecha pasada | Bruno | Igual que R03 | pendiente | Local OK 2026-12-29 |
| R06 | Programado sin fecha | Bruno | Igual que R03; no se crea como inmediato | pendiente | Local OK 2026-12-29 |
| C01 | Electricidad inmediata | Bruno + `verificar.sql` | Caso creado y una fila en `assistance_questionnaire_response` con 3 respuestas; en Telasist, la descripción del cliente y "Falla eléctrica" | pendiente | Simulada |
| C02 | Programada, sábado 18:00 | Bruno + `verificar.sql` | `programmed` = 1, misma fecha en Telasist | pendiente | |
| C03 | Programada en UTC | Bruno + `verificar.sql` | 16:00 UTC queda como 10:00 de México en K2 y Telasist | pendiente | |
| C04 | Sin descripción | Bruno | Telasist recibe el texto tomado del comentario | pendiente | Simulada |
| D01 | Póliza con caso abierto | C01 y luego D01 | `AGENT` / `OPEN_CASE` | pendiente | Simulada |
| D02 | Validación previa, electricidad | C01 y luego D02 | "La poliza tiene casos abiertos" | pendiente | Simulada |

## Regresión

| # | Caso | Pasos / SQL | Esperado | Resultado | Evidencia |
|---|------|-------------|----------|-----------|-----------|
| C05 | Plomería, payload actual | Bruno + `verificar.sql` | "Plomeria - Fuga de agua", lugar "Cocina", sin fila en `assistance_questionnaire_response` | pendiente | Simulada |
| C06 | Plomería en domingo | Bruno | Se crea, como hoy | pendiente | |
| D03 | Validación previa, plomería | C05 y luego D03 | "La poliza tiene casos abiertos"; puede ser un cambio visible en prod | pendiente | Simulada |
| G01 | MELI en horario | Payload de MELI en dev | Se crea sin pedir cuestionario | pendiente | Simulada |
| G02 | MELI fuera de horario | Igual, fuera de horario | HTTP 422 con el mensaje actual | pendiente | Simulada |
| G03 | Canal tradicional | `create_home_assistance_cases_from_list` con un folio | Se crea sin pedir cuestionario | pendiente | |
| G04 | Asistencia vial | `validate_remaining_assists` con un servicio vial | Sin cambios | pendiente | |

## Aviso de proveedor asignado

Requiere que Telasist pase el folio a "Asignado". Usar un teléfono propio en la variable `telefono`.

| # | Caso | Pasos / SQL | Esperado | Resultado | Evidencia |
|---|------|-------------|----------|-----------|-----------|
| A01 | Plomería inmediata y programada | Asignar los casos C05 y C06 | Llegan las plantillas de plomero | pendiente | Simulada |
| A02 | Electricidad inmediata y programada | Asignar los casos C01 y C02 | Llegan las de electricista | pendiente | Simulada |
| A03 | Electricidad sin plantilla activa | Asignar sin las filas de electricista | No llega mensaje; queda aviso en el log | pendiente | Simulada |

**Limpieza:** anotar los `case_id` creados y cancelarlos en K2 y Telasist al terminar.
