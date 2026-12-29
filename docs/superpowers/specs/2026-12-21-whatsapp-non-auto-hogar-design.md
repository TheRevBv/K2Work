# WhatsApp Non Auto: núcleo común de asistencias de hogar

Estado: **aprobado el 2026-12-21**. Piloto: **electricidad**.
Análisis previo: `docs/tareas/whatsapp-non-auto-hogar.md`.

## 1. Objetivo

Que las cinco asistencias de hogar por WhatsApp (plomería, electricidad, cerrajería, handyman, cristalería) usen un
solo flujo en K2, donde agregar un servicio sea agregar su definición y no copiar código.

**Metas**
- Electricidad completa de punta a punta, según el Figma.
- Reglas de negocio en K2, en un solo lugar y con pruebas.
- Plomería y MELI siguen funcionando sin que Blip cambie nada.

**Fuera de alcance**
- Conversación, menús, formularios, CSAT y NPS (Blip; el NPS actual no cambia).
- "Tecnología", que aparece en el menú sin flujo diseñado.
- Pantallas nuevas en el admin.
- Editar desde el admin qué respuesta excluye. Las preguntas sí se editan ahí (sección 4.1).

**Sería un fracaso si** cada servicio termina con su propio `if` en los endpoints, o si se rompe plomería en producción.

## 2. Supuestos

| # | Supuesto | Si resulta falso |
|---|---|---|
| S1 | Blip lleva la conversación y cuenta los intentos; K2 aplica las reglas y no guarda estado de la conversación | Cambian los endpoints de la sección 5 |
| S2 | El Outbound IVR lo dispara otro sistema; K2 recibe la misma solicitud que en Inbound | Se agrega un envío de plantilla |
| S3 | Blip puede entregar las fotos como URL HTTPS descargable | Cambia solo la fase de fotos |
| S5 | El módulo de cuestionarios dinámicos está, o estará, en producción antes que electricidad | Las preguntas se definen en código |
| S4 | Telasist no recibe fotos; se consultan en el caso de K2 | Se amplía `CanonicalBuilder` |

S1 fue aceptado como supuesto de trabajo; no está confirmado con el equipo de Blip.

## 3. Enfoques considerados

| Enfoque | A favor | En contra |
|---|---|---|
| `if` por servicio en el código actual | Rápido para uno | Multiplica por cinco la lógica dispersa |
| **Núcleo común + definición por servicio, con preguntas del módulo de cuestionarios** (elegido) | Reglas juntas y comprobables; preguntas editables sin deploy; el servicio nuevo es configuración | Refactor acotado |
| Todo configurable en BD | Cambios sin deploy | Demasiado para cinco servicios; reglas sin pruebas |

## 4. Estructura

Paquete nuevo `apiserver/ix/apps/non_auto/home/`:

| Archivo | Responsabilidad | Patrón |
|---|---|---|
| `definitions.py` | `HomeServiceDefinition` y `HOME_SERVICES`, indexado por el `ServiceType` existente | Registry |
| `policy_validation.py` | Validación con los datos que capturó el cliente: S6 y Chubbnet | Strategy |
| `questionnaire.py` | Lee el cuestionario publicado del servicio con `DynamicFormsService` | Adapter |
| `exclusions.py` | Evalúa respuestas contra el cuestionario y la definición | Reglas como datos |
| `scheduling.py` | Días, horario y anticipación | Función pura |
| `photos.py` | Descarga, valida y adjunta fotos | — |
| `service.py` | Orquesta lo anterior; lo llaman los endpoints | Facade |
| `enums.py`, `schemas.py` | Resultados, motivos y contratos | — |

`CanonicalBuilder` sigue siendo el único que conoce el formato de Telasist.

```python
@dataclass(frozen=True)
class HomeServiceDefinition:
    service_type: ServiceType
    exclusions: Mapping[str, str | None]
    template_immediate: str
    template_scheduled: str
    allows_immediate: bool = True
    min_business_days: int = 0
    questionnaire_required: bool = True
```

`exclusions` va de `code` de la pregunta a la respuesta que excluye. Con `None` la respuesta se guarda pero no excluye.

### 4.1 Cuestionarios dinámicos

Se reutiliza `apps/dynamic_forms`, que ya ofrece editor en el admin, borrador y publicación, historial, preguntas
condicionales y asignación por servicio (`dynamic_form_services`).

| Vive en el módulo | Vive en código |
|---|---|
| Textos, opciones, orden, condicionales y obligatoriedad | Qué respuesta excluye, plantillas y reglas de agenda |

La exclusión decide si se da cobertura, así que se queda en código con pruebas: editar un texto no debe cambiarla.

- Las preguntas se identifican por `code`, nunca por id: los ids no coinciden entre dev y producción.
- **Falla segura:** si una pregunta con regla ya no existe, falta su respuesta o el valor no es una opción válida, el
  resultado no es `CONTINUE`. Lo primero se registra como error y va a `AGENT`; lo demás responde 400.
- Cada servicio admite **un solo** cuestionario (`service_id` es único). Por eso los IDs repetidos de la sección 7
  bloquean el diseño: con el mismo ID, los servicios compartirían preguntas.
- La pantalla de casos del admin también usa el cuestionario asignado: al operador le aparecerán estas preguntas.
- Las respuestas **no** se guardan en `form_responses`: esa tabla es de siniestros, exige sponsor y no apunta al caso.

**Electricidad.** Los códigos son los que el módulo genera a partir del texto:

| `code` | Pregunta | Excluye |
|---|---|---|
| `es_accesorio_o_aparato` | ¿Es accesorio o aparato? | Sí |
| `hay_que_romper_pared_o_piso` | ¿Hay que romper pared o piso? | `None` hasta que UX confirme |
| `lo_causo_algo_externo` | ¿Lo causó algo externo? | Sí |

Plomería se registra con `questionnaire_required=False` hasta que Blip publique su cuestionario nuevo.

**Patrones descartados:** máquina de estados (la conversación vive en Blip), una clase por servicio (solo cambian
datos) y eventos/colas (no hay volumen que lo pida).

## 5. Contratos

Mismos roles y `@wrappers.auth` que los endpoints actuales de WhatsApp.

### 5.0 `GET /v2/wa/home/services/<service_id>/questionnaire` (nuevo)

Traduce el `service_id` y devuelve el cuestionario publicado, con el formato de
`/v1/dynamic-forms/services/<id>/questionnaire`. Si el formulario de Blip es fijo, no se construye: basta con que envíe
los mismos `code`.

### 5.1 `POST /v2/wa/home/evaluate_exclusions` (nuevo)

```json
{"service_id": 455, "answers": {"es_accesorio_o_aparato": "No", "hay_que_romper_pared_o_piso": "No", "lo_causo_algo_externo": "No"}}
```

### 5.2 `POST /v2/wa/home/validate_policy` (nuevo)

```json
{"service_id": 455, "policy_number": "CD43876542", "policy_type": "CHUBBNET",
 "item_number": 1, "insured_number": "98765432", "zip_code": "66220"}
```

Para S6: `"policy_type": "S6"`, `"birth_date": "1995-06-12"`, `"zip_code"`. K2 obtiene `DayBorn` y `YearBorn` de la fecha.

Orden: datos del cliente → estatus vigente → plan de hogar → caso abierto.

### 5.3 Respuesta común

```json
{"code": 200, "data": {"result": "AGENT", "reason": "EXCLUDED"}}
```

`result`: `CONTINUE`, `RETRY` o `AGENT`. Blip decide el mensaje con esos dos campos, sin interpretar textos.

| `reason` | `result` | Pantalla |
|---|---|---|
| `EXCLUDED` | `AGENT` | Atención personalizada |
| `INVALID_DATA` | `RETRY` | Datos incorrectos; Blip pasa a agente tras 2 intentos |
| `POLICY_NOT_ELIGIBLE` | `AGENT` | Póliza requiere atención personalizada |
| `OPEN_CASE` | `AGENT` | Sin pantalla en Figma; por definir con UX |
| `SCHEDULE_NOT_ALLOWED` | `RETRY` | Volver a agendar; agente al tercer intento |
| `UPSTREAM_UNAVAILABLE` | `RETRY` | Sin conexión |
| `CONFIG_ERROR` | `AGENT` | Atención personalizada; cuestionario sin publicar o distinto de las reglas |

`INVALID_DATA` no indica cuál dato falló, para no facilitar adivinar datos de un asegurado.

### 5.4 `POST /v2/wa/create_home_assistance_case` (se amplía)

Campos nuevos, todos opcionales en el schema:

```json
{"cuestionario": {"es_accesorio_o_aparato": "No", "hay_que_romper_pared_o_piso": "No", "lo_causo_algo_externo": "No"},
 "descripcion": "No hay luz en la cocina",
 "fotos": ["https://..."]}
```

- K2 vuelve a evaluar exclusiones y horario al crear; no confía en que Blip lo haya hecho.
- Si `questionnaire_required` y falta `cuestionario`, responde 400. No aplica a MELI ni a folios del canal tradicional.
- `programado` y `fecha_programada` no cambian.
- La respuesta de éxito no cambia: `{"code": 200, "data": {"assistanceCase": <id>}}`.

## 6. Reglas

**Agenda:** lunes a sábado, 9:00 a 18:00, hora de México, fecha futura. Aplica a los casos de WhatsApp cuyo servicio
usa el flujo nuevo (`questionnaire_required`); plomería queda igual hasta activarlo.
Una solicitud inmediata fuera de horario se acepta, como hoy. Los festivos no se bloquean porque el diseño no los menciona.

**Descripción hacia Telasist:** si llega `descripcion`, alimenta `descripcionServicio`; `tipoFalla` usa el
`failure_type` del servicio. Sin `descripcion`, se conserva la extracción actual desde `comment`.

**Fotos:** máximo 10, JPG o PNG, con límite de tamaño configurable. Solo se descargan de hosts permitidos en
configuración, por HTTPS y sin seguir redirecciones. Se guardan como `Attachment` + `AssistanceCaseAttachment`,
después de crear el caso. Si una falla, se registra y el folio sigue adelante.

**Aviso de proveedor asignado:** `send_non_auto_status_update` toma la plantilla de la definición. Sin definición o sin
plantilla activa, no envía y lo registra; nunca manda la de plomero a otro servicio.

## 7. Correcciones previas necesarias

1. `validate_remaining_assists` debe traducir el `service_id` igual que la creación.
2. `ChubbHomePolicy.validate_policy` usa, para Chubbnet, el asegurado y CP **de la propia póliza**, así que no comprueba
   lo que escribió el cliente. La Strategy envía los datos capturados. Los usos actuales de ese método no se tocan.
3. `ServiceMapper.get_description` y `get_failure_type` no pasan `is_prod_env`.
4. `service_id_map` debe tener un `prod_service_id` distinto por servicio. El SQL de ejemplo repite 485; si la tabla real
   está igual, electricidad se confundiría con plomería al avisar al cliente.

## 8. Base de datos

Script SQL con rollback, sin alembic:
- Tabla `assistance_questionnaire_response` (decisión del 2026-12-29, reemplaza la columna `questionnaire`): caso, `form_id`, servicio, origen y,
  por pregunta, `code`, texto y respuesta. Guardar el texto conserva lo que vio el cliente aunque después se edite el cuestionario.
- Cuestionario de electricidad: se captura y publica en el admin, o con script si se necesita igual en cada ambiente.
- `outbound_template_configs`: filas `electrician_immediate` y `electrician_assignment`.
- `service_id_map`: corrección de IDs, solo si la verificación lo confirma.

## 9. Fases

| Fase | Contenido | Se puede liberar sola |
|---|---|---|
| 0 | Verificar IDs, módulo de cuestionarios por ambiente, tipo de póliza en SIT y plantillas; pruebas del comportamiento actual de plomería | — |
| 1 | Correcciones de la sección 7 | Sí |
| 2 | Definiciones, exclusiones, validación de póliza y agenda, con electricidad | Sí; sin efecto hasta que Blip lo llame |
| 3 | Descripción, cuestionario guardado y plantillas de electricista | Sí |
| 4 | Fotos | Sí |
| 5 | Cerrajería y cristalería: definición, plantillas y pruebas | Sí |
| 6 | Handyman: solo agenda, 3 días hábiles, tipo de oficio | Sí |

Handyman va al final por ser el único con reglas de agenda propias.

**Liberación:** Blip controla la exposición con la opción del menú. Primero se despliega K2 y después se activa en Blip.
Para revertir, se oculta la opción; los cambios de K2 son compatibles hacia atrás.

## 10. Pruebas

- **Regresión:** crear plomería, MELI y canal tradicional con los payloads actuales da el mismo resultado.
- **Exclusiones:** ninguna, una y todas; respuesta faltante; código desconocido; `hay_que_romper_pared_o_piso` no excluye; pregunta con regla borrada en el módulo; cuestionario sin publicar.
- **Póliza:** S6 y Chubbnet correctas; CP, nacimiento, inciso y asegurado incorrectos; Chubb caído; póliza no vigente; sin plan; caso abierto.
- **Agenda:** sábado 18:00 sí, 18:01 no, domingo no, fecha pasada no, zona horaria.
- **Fotos:** 0, 10 y 11; host no permitido; tipo inválido; una descarga fallida no cancela el folio.
- **Telasist:** el payload de electricidad lleva descripción y tipo de falla correctos.
- **Plantillas:** electricista inmediato y programado; servicio sin plantilla no envía.
- **Bruno:** colección del flujo completo con `k2-bruno`.

## 11. Por confirmar

| Con | Pregunta | Bloquea |
|---|---|---|
| Blip | ¿Aceptan los contratos de la sección 5? ¿Quién llama hoy a "API Validate"? | Fase 2 |
| Chubb SIT | ¿Qué campo distingue S6 de Chubbnet? El código espera `Source`, pero K2 nunca lo asigna. Mientras tanto Blip envía `policy_type` | Fase 2 |
| BD | IDs reales de `service_id_map` en dev y prod | Fase 1 |
| Equipo K2 | ¿El módulo de cuestionarios ya está en producción? ¿Los servicios de hogar ya tienen uno asignado? | Fase 2 |
| Blip | ¿El formulario se arma con lo que devuelve K2 o es fijo? | Define si se construye 5.0 |
| UX | ¿Romper pared o piso excluye en electricidad? ¿Qué se muestra con un caso abierto? | Se puede avanzar |
| Blip / Meta | Plantillas de electricista aprobadas | Fase 3 |
| Blip | ¿Cómo entrega las fotos? | Fase 4 |
| Telasist / Blip | ¿Quién dispara el Outbound? | Se puede avanzar |
