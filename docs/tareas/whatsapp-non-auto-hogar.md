# WhatsApp Non Auto — asistencias de hogar

Análisis del 2026-12-21. Sin rama ni ticket todavía.
Time Tracker: BAU

Enfoque elegido: **núcleo común + configuración por servicio**, con electricidad como piloto.
Diseño: `docs/superpowers/specs/2026-12-21-whatsapp-non-auto-hogar-design.md`.

## Diseños (Figma, página MVP)

| Servicio | fileKey |
|---|---|
| Plomería | `lrhbyeXQxv3cty55mNmlah` |
| Electricidad | `H6udZXJAhEVKs74gvnOTn8` |
| Cerrajería | `qqBanHVpw5eUD83q1YAHAw` |
| Handyman (Técnico Experto) | `PXPl8pXsVArdvxQDzGvXBT` |
| Cristalería | `PHMuIrFYtSSrix4qtfzNeH` |

Se leyeron los textos de los cinco archivos. Cada uno trae dos entradas: **Inbound** (menú) y **Outbound IVR**
(IVR CDS / Telasist → WhatsApp, botón "Comenzar"). Después de la entrada el flujo es el mismo.

## Flujo común

1. Inicio de solicitud (Sí / No).
2. Cuestionario de exclusiones. Con uno o más triggers, pasa a un agente.
3. Póliza (10 caracteres) → "API Validate": Chubbnet o S6.
   - Chubbnet: inciso, número de asegurado, CP.
   - S6: fecha de nacimiento, CP.
4. Datos incorrectos: tras 2 intentos erróneos, agente.
5. "Api Auth": póliza válida, vigente y con plan de hogar. Si no, agente.
6. Conexión con API Chubb y API K2. Si falla, mensaje de reinicio.
7. Descripción de la solicitud y hasta 10 fotos.
8. Agendar o Inmediata. Agenda: lunes a sábado, 9 am a 6 pm; al tercer intento, agente.
9. Folio → confirmación → recordatorio de seguridad → CSAT → NPS.

## Diferencias por servicio

| Servicio | Pregunta | Respuesta que excluye | Evidencia |
|---|---|---|---|
| Plomería | ¿Puedes ver la fuga? | No | imagen |
| | ¿Es drenaje o caño tapado? | Sí | imagen |
| | ¿La fuga viene de un aparato? | Sí | imagen |
| | ¿El tubo está en mal estado? | Sí | imagen |
| Electricidad | ¿Es accesorio o aparato? | Sí | deducida |
| | ¿Hay que romper pared o piso? | **por confirmar** | el camino normal muestra "Sí" marcado |
| | ¿Lo causó algo externo? | Sí | deducida |
| Cerrajería | ¿Es cerradura de tu hogar? | No | deducida del camino normal |
| | ¿Es cerradura electrónica? | Sí | deducida del camino normal |
| | ¿Hay daño en la puerta? | Sí | deducida del camino normal |
| Handyman | ¿Qué servicio necesitas? (plomería, carpintería, pintura, otro) | por confirmar si "Otro" excluye | imagen |
| | ¿Es una obra mayor o remodelación? | Sí | imagen |
| | ¿Es en la propiedad asegurada? | No | imagen |
| Cristalería | ¿El cristal está completamente roto? | No | deducida, sin imagen |
| | ¿Alguna autoridad lo dañó? | Sí | deducida, sin imagen |

- **Handyman** solo se agenda (no hay "Inmediata"), con 3 días hábiles de anticipación.
- **Cerrajería** avisa que no se expiden duplicados de llaves.

## Inconsistencias del diseño

- El mensaje de "póliza requiere atención personalizada" dice "solicitud de cristalería" en los cinco archivos.
- Handyman, outbound: pregunta por "asistencia de cristalería".
- El menú del archivo de plomería no incluye "Instalación Vidriería"; los otros sí.
- Cristalería, outbound inmediato: el recordatorio omite "mayor de edad".

## Hallazgos en K2 (lectura de código, sin ejecutar)

- `whatsApp/endpoints/ticket_creation.py` `validate_remaining_assists`: usa el `service_id` recibido sin
  `resolve_internal_service_id`; la creación sí lo traduce. Si los IDs difieren, se omite la revisión de caso abierto.
- `whatsApp/utils/utils.py` `validate_home_policy`: sin llamadores. El flujo solo consulta `Policy/Detail`, así que
  no compara CP, nacimiento, inciso ni asegurado contra Chubb.
- `svc/telasist/builders.py`: tipo de falla y lugar se extraen de `member_comment` por frases; solo plomería tiene extractor.
- `whatsApp/utils/non_auto_utils.py` `send_non_auto_status_update`: siempre usa plantillas de plomero.
- `svc/telasist/mappers.py` `get_description` / `get_failure_type`: llaman `get_by_service_id` sin `is_prod_env`.
- Sin soporte encontrado para fotos en el flujo de WhatsApp.
- `apps/dynamic_forms`: cuestionarios dinámicos asignables por servicio (uno por `service_id`). Se reutiliza para las preguntas;
  no guarda qué respuesta excluye.
- `models/service_id_map.py`: el SQL de ejemplo pone `prod_service_id` 485 en los seis servicios. Falta verificar la tabla real
  (dev no accesible desde la máquina local).

## Pendientes

1. Reparto Blip / K2: quién llama a "API Validate", quién aplica exclusiones, dónde se guardan las fotos.
2. Quién dispara el outbound (IVR CDS, Telasist) y si K2 participa.
3. Confirmar con UX las exclusiones marcadas como "por confirmar" y las deducidas.
4. IDs reales de `service_id_map` en dev y prod.

## Plan

`docs/superpowers/plans/2026-12-21-whatsapp-non-auto-hogar.md` (fases 0 a 3, electricidad).

## Avance (2026-12-21)

Rama local `feat/whatsapp-non-auto-hogar` (nombre provisional, falta ticket), desde `origin/dev`. Sin push.

| Tareas | Estado |
|---|---|
| 1 a 8 | En 7 commits locales. Falta el SQL de plantillas de electricista |
| 0 y 9 | Pendientes |

- Pruebas: 173 pasan (hogar y Telasist), todas simuladas. Sin prueba contra BD, Chubb SIT ni Blip; no se corrió la suite completa.
- `validate_remaining_assists` pasaba el ID de Blip a `obtain_member_id`, que espera el interno. Si difieren, la póliza de hogar se
  trataba como vial y la revisión de caso abierto podía saltarse. Con el arreglo, plomería puede empezar a rechazar por caso abierto.
- Una pregunta con regla que esté oculta en el admin da `CONFIG_ERROR` (agente).
- Aplicar `apiserver/sql/assistance_questionnaire_response.sql` antes de desplegar.
- Con IDs repetidos en prod, plomería dejaría de avisar "proveedor asignado". Bloquea la liberación.
- Mejora aparte: `ChubbHomePolicy` registra `response.text` completo cuando Chubb responde con error.

## QA

- Matriz: `docs/tareas/whatsapp-non-auto-hogar/matriz-qa.md` (46 casos, todos pendientes en dev).
- Bruno: `datos/whatsapp-non-auto-hogar/bruno/` (34 requests; comprobados contra la app en memoria con BD y Chubb simulados).

## IDs en `service_id_map` (tabla de dev, 2026-12-29)

El proxy de dev ya no funciona: las consultas las corre el usuario en Cloud SQL Studio.

| Código | provider / qa | prod |
|---|---|---|
| PLOMERIA | 444 | 485 |
| ELECTRICIDAD | 455 | 486 |
| CERRAJERIA | 451 | 486 |
| VIDRIERIA | 456 | 487 |
| ALBANILERIA | 457 | 488 |
| HANDYMAN | 458 | 489 |
| Plomeria, Electricidad, Cerrajeria, Vidrieria, Instalaciones electricas | 474, 475, 476, 477, 484 | 0 |

- En dev no hay `qa_service_id` repetidos: no bloquea las pruebas.
- La columna `prod_service_id` es la copia de dev; falta consultar la tabla de prod.
- Si prod repite 486, electricidad se queda sin aviso de proveedor asignado y cerrajería se envía a Telasist como electricidad
  cuando se resuelve por ID interno. Plomería (485) no se ve afectada.
- **Confirmado en dev:** `code = 'PLOMERIA'` devuelve dos filas, 444 (`K2`) y 474 (`Telasist`), porque MySQL ignora mayúsculas.
  `ServiceType.get_service_id` toma `.first()` sin orden, así que puede devolver 474. Corregido: ahora exige `code` exacto
  (`enums.py` y `ix/tests/non_auto/test_service_type.py`, commit local 9a992bcd).
- Pruebas del 2026-12-29: 178 pasan (hogar y Telasist). Resto de la suite: 114 fallas o errores, los mismos con y sin la corrección
  (la mayoría por falta de MySQL local). `test_integration_hdi.py` llama al ambiente de pruebas real de HDI: excluirlo.
- 474, 475, 476, 477 y 484 son servicios de MELI en `assistance_service`.

## Estado de dev (2026-12-29, `previos.sql`)

- Columna `questionnaire`: el usuario la agregó ese día; ya no se usa y hay que quitarla (ver abajo).
- Cuestionario: 455 no tiene ninguno. El único ligado a un ID de hogar es el form 20, de grúa, en 475 (Meli Electricista).
- Plantillas: activas las dos de plomero (`dev_plomeria_agenda_v3`, `dev_inmediata_plomeria_v3`); faltan las dos de electricista.

## Merge de origin/dev (2026-12-29)

- Merge local `bbce333c`, sin conflictos ni push. Las 178 pruebas de hogar y Telasist pasan.
- `dev` agregó `zipstream-ng==1.9.3` en `requirements.txt`; sin él no carga la app. Ya instalado en `~/.venvs/k2`.
- Hay 19 fallas nuevas, todas en pruebas de reembolsos, código que esta rama no toca. Las otras 111 ya existían.

## Respuestas en tabla propia (2026-12-29)

Decisión del usuario: las respuestas van en `assistance_questionnaire_response`, no en una columna de `non_auto_assistance_case`.

- Un registro por caso y cuestionario, con `service_id`, origen, respuestas en JSON y auditoría. Sirve para cualquier servicio.
- `form_responses` no se toca: es de siniestros, exige sponsor y módulo, y no apunta al caso.
- Por ahora solo escribe electricidad por WhatsApp. Plomería y MELI no usan la tabla.
- Dev: crear la tabla y ejecutar `ALTER TABLE non_auto_assistance_case DROP COLUMN questionnaire;`. En prod la columna nunca existió.
- Mejora aparte: el cuestionario de grúa se guarda como texto en los comentarios y el backend lo lee con expresiones regulares
  (`svc/assistance_case_questionnaire.py`); podría usar esta tabla.
- Cuestionario de electricidad por script: `datos/whatsapp-non-auto-hogar/cuestionario-electricidad.sql` (repetible; no deja historial ni autor).
  Probado junto con la tabla nueva en un MySQL 8.0 temporal, con esquema tomado de los modelos. Cuestionario ya creado en dev: form 128, publicado y asignado a 455 (2026-12-29).
- Tabla nueva en commit local `261929d1`. Confirmado en dev el 2026-12-29: la tabla existe y la columna ya no.
- Rama subida a `origin` con el nombre provisional (2026-12-29). Falta desplegar en dev.
- Patch para la VDI: `datos/whatsapp-non-auto-hogar/whatsapp-non-auto-hogar.patch` (39 archivos, base `origin/dev` 1efcd8a4). Aplica también sin ese commit. Falta aplicarlo en la VDI.
- Código desplegado en la versión `blip` de dev (2026-12-29), sin tráfico. Las URL `appspot.com` ya no aceptan llamadas externas desde
  el 2026-12-20, así que Bruno y Blip no llegan a esa versión. Falta que infraestructura dé una ruta. Ningún caso de la matriz probado aún.
- Bruno en local (2026-12-29): 19 casos correctos (E01 a E10, P07 a P09, R01 a R06), sin crear casos. Detalle en la matriz. Falta dev.
