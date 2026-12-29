# WhatsApp Non Auto hogar: plan de implementación (electricidad)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Que electricidad funcione de punta a punta por WhatsApp sobre un núcleo común de hogar, sin cambiar plomería ni MELI.

**Architecture:** Un paquete nuevo, `ix/apps/non_auto/home/`, reúne definición por servicio, exclusiones, póliza y agenda. Los endpoints de WhatsApp solo lo llaman. Las preguntas vienen de `apps/dynamic_forms`; qué respuesta excluye vive en código.

**Tech Stack:** Python 3.14 (`~/.venvs/k2`), Flask 3.1, SQLAlchemy 2.0, MySQL, pytest 9.

**Spec:** `docs/superpowers/specs/2026-12-21-whatsapp-non-auto-hogar-design.md`

## Alcance

Cubre las fases 0 a 3 del diseño. Las demás tendrán su propio plan:

| Fase | Qué falta para planearla |
|---|---|
| 4. Fotos | Cómo las entrega Blip |
| 5. Cerrajería y cristalería | Confirmar exclusiones con UX |
| 6. Handyman | "Otro", festivos y si el sábado cuenta; aquí entran `allows_immediate` y `min_business_days` |

El endpoint 5.0 (entregar el cuestionario) solo se construye si Blip arma el formulario con lo que devuelve K2.

**Precisiones al diseño**
- Cambio del 2026-12-29: las respuestas van en la tabla `assistance_questionnaire_response`, no en la columna `questionnaire` de la tarea 7.
- Exclusiones y agenda se validan al crear solo si `questionnaire_required` es verdadero. Plomería queda igual hasta activar su flujo nuevo.
- Se agrega el motivo `CONFIG_ERROR` (`AGENT`): cuestionario sin publicar o distinto de las reglas.

## Global Constraints

- Código en `/home/therevbv/Código/personal/K2-Full-Portal/apiserver`; las rutas de abajo son relativas a esa carpeta.
- Rama nueva desde `origin/dev`, con prefijo de ticket. Sin worktrees.
- **Sin commit, push ni PR sin confirmación del usuario.** Al cerrar cada tarea se propone el commit; nunca `Co-Authored-By` ni `Claude-Session`.
- Sin comentarios narrativos en el código. Funciones pequeñas; reutilizar enums y constantes existentes.
- BD: solo `local` y `dev`, con `bin/k2-sql`. Sin alembic: script SQL con rollback.
- Plomería, MELI (`meli_folio`) y canal tradicional (`folio`) no cambian de comportamiento.
- Preguntas por `code`, nunca por id. `INVALID_DATA` nunca dice qué dato falló.
- Pruebas sin BD ni red: `~/.venvs/k2/bin/python -m pytest <ruta> -q --disable-warnings`. Para un endpoint, `inspect.unwrap(funcion)` dentro de `app.app_context()`, con `g.json` y `g.current_user` asignados.

## Review Focus

1. El admin guarda la opción como "Si" y la regla dice "Sí": debe excluir igual (tarea 3).
2. `programado: "SI"` sin fecha: se rechaza; hoy se crearía como inmediato (tarea 4).
3. Fecha con `Z` u otra zona: se valida y se envía a Telasist en hora de México (tarea 4).
4. CP con cero inicial o espacios (`" 06600 "`): llega a Chubb como `"06600"` (tarea 5).
5. `descripcion` vacía o solo espacios: se usa el texto actual, no uno en blanco (tarea 7).

---

### Task 0: Verificaciones previas (usuario o VDI)

Las tareas 1 a 8 se pueden programar sin esto. **Nada se libera hasta cerrarlo.**

- [ ] **IDs**, en dev y prod:
  ```sql
  SELECT code, provider_service_id, qa_service_id, prod_service_id, is_active
  FROM service_id_map WHERE domain = 'HOME';
  ```
  Pasa si cada fila activa tiene un `prod_service_id` distinto y existente en `assistance_service`. Si se repite, preparar la corrección con su rollback.
- [ ] **Variable `HOGAR_SERVICIO_PLOMERIA`:** en prod debe ser el `prod_service_id` de plomería; sin ella se usa 444 y no se extrae el tipo de fuga.
- [ ] **Cuestionarios:** `dynamic_form_services` existe en prod, y ver si los IDs de hogar ya tienen uno.
- [ ] **Chubb SIT:** `Policy/Validate` con una póliza S6 y una Chubbnet, con datos correctos e incorrectos. Anotar HTTP e `isSuccess`; la tarea 5 supone `isSuccess: true` = válida y HTTP 4xx = datos incorrectos.
- [ ] **Plantillas:** nombres aprobados en Blip para electricista inmediato y programado.
- [ ] Anotar resultados en `docs/tareas/whatsapp-non-auto-hogar.md`.

---

### Task 1: Proteger Telasist con pruebas y corregir `ServiceMapper`

**Files:**
- Modify: `ix/svc/telasist/mappers.py` (`ServiceMapper`)
- Modify: `ix/tests/test_telasist_units.py` (4 pruebas que hoy fallan por falta de contexto)
- Test: `ix/tests/non_auto/__init__.py`, `ix/tests/non_auto/test_canonical_builder_home.py`

**Interfaces:**
- Produces: fixture `patch_service_type(service_type: ServiceType)` en `ix/tests/non_auto/conftest.py`, que evita la consulta a `service_id_map`. Para plomería, `get_service_id` devuelve `TelasistConfig.SERVICE_ID_PLOMERIA`; ese ID activa la extracción de fuga y lugar.

- [ ] **Step 1:** Prueba de regresión de `CanonicalBuilder.build()["detalleServicio"]`; debe pasar con el código actual:
  - Plomería, comentario `"¿Qué tipo de fuga es? Agua\n¿En qué parte del domicilio se encuentra el daño? Cocina"` → `tipoFalla == "Fuga de agua"`, `descripcionServicio == "Plomeria - Fuga de agua"`, `lugarFalla == "Cocina"`.
  - MELI (`meli_folio`, `provider_service_id` 484) → descripción y falla de `MELI_FAILURE_DESCRIPTIONS[484]`.
- [ ] **Step 2:** Prueba que falla (`TypeError`): con `ServiceType.get_service_id` simulado, `ServiceMapper.get_description(455) == "Electricidad"` y `get_failure_type(455) == "Falla eléctrica"`.
- [ ] **Step 3:** Hacer que ambos métodos usen `ServiceMapper.get_service_type(service_id)`.
- [ ] **Step 4:** Simular `get_service_id` en las 4 pruebas rotas, sin cambiar lo que comprueban.
- [ ] **Step 5:** `pytest ix/tests/non_auto ix/tests/test_telasist_units.py` → 0 fallas. Proponer commit.

---

### Task 2: Cobertura compartida y traducción del ID

**Files:**
- Modify: `ix/whatsApp/utils/utils.py` (función nueva)
- Modify: `ix/whatsApp/endpoints/ticket_creation.py` (`validate_remaining_assists`)
- Test: `ix/tests/non_auto/test_home_coverage.py`

**Interfaces:**
- Produces: `review_home_coverage(poliza: dict | None, service_id: int) -> dict` en `utils.py`. `service_id` es el interno. Devuelve las mismas respuestas que hoy da la rama de hogar.

- [ ] **Step 1:** Pruebas de `validate_remaining_assists` para hogar, que pasan con el código actual: póliza `None` → `CANNOT_VALIDATE_POLICY_RESPONSE`; no vigente → `EXPIRED_POLICY_RESPONSE`; sin plan → `CANNOT_FIND_PLAN_RESPONSE`; `in_use: 1` → `OPEN_CASE_RESPONSE`; `in_use: 0` → `remaining_assistances == 998`.
- [ ] **Step 2:** Prueba que falla: con `resolve_internal_service_id` → 900 para 455, `obtain_member_id` y `get_assistanceplans_amount_by_service` reciben 900.
- [ ] **Step 3:** Mover la rama de hogar a `review_home_coverage` y llamarla con el ID traducido. `is_home_provider_service_id` sigue recibiendo el ID original.
- [ ] **Step 4:** `pytest ix/tests/non_auto` → 0 fallas. Proponer commit.

---

### Task 3: Definición, cuestionario y exclusiones

**Files:**
- Create: `ix/apps/non_auto/home/{__init__,enums,definitions,questionnaire,exclusions}.py`
- Modify: `ix/tools/definitions/whats_app.py`
- Test: `ix/tests/non_auto/test_definitions.py`, `ix/tests/non_auto/test_exclusions.py`

**Interfaces:**
- Produces:
  ```python
  # enums.py
  class HomeResult(str, Enum): CONTINUE, RETRY, AGENT
  class HomeReason(str, Enum):  # cada valor es igual a su nombre
      EXCLUDED, INVALID_DATA, POLICY_NOT_ELIGIBLE, OPEN_CASE
      SCHEDULE_NOT_ALLOWED, UPSTREAM_UNAVAILABLE, CONFIG_ERROR

  @dataclass(frozen=True)
  class HomeDecision:
      result: HomeResult
      reason: HomeReason | None = None
      def to_dict(self) -> dict   # {"result": "AGENT", "reason": "EXCLUDED"}

  class HomeRequestError(ValueError)   # petición mal formada; el endpoint responde 400

  # definitions.py
  HomeServiceDefinition(service_type, exclusions, template_immediate, template_scheduled, questionnaire_required=True)
  HOME_SERVICES: dict[ServiceType, HomeServiceDefinition]
  get_definition(provider_service_id: int) -> HomeServiceDefinition | None
  get_definition_by_internal_id(service_id: int) -> HomeServiceDefinition | None

  # questionnaire.py
  get_home_questionnaire(service_id: int) -> dict | None     # ID interno; DynamicFormsService.resolve_form_by_service
  build_snapshot(questionnaire: dict, answers: dict) -> dict # {"form_id", "answers": [{"code", "question", "answer"}]}

  # exclusions.py
  evaluate_exclusions(definition, questionnaire: dict | None, answers: dict[str, str]) -> HomeDecision
  ```

- [ ] **Step 1: Pruebas de definiciones.** `HOME_SERVICES` tiene solo `PLUMBING` y `ELECTRICITY`.
  - Electricidad: `{"es_accesorio_o_aparato": "Sí", "hay_que_romper_pared_o_piso": None, "lo_causo_algo_externo": "Sí"}`, plantillas `electrician_immediate` y `electrician_assignment`.
  - Plomería: `exclusions == {}`, `questionnaire_required is False` y sus constantes `PLUMBER_*`.
  - ID desconocido → `None`, nunca handyman. ID interno que coincide con dos servicios → `None` y `logging.error`.
- [ ] **Step 2: Pruebas de exclusiones**, con un cuestionario en el formato de `resolve_form_by_service` (`tabs[].fields[]` con `code`, `label`, `required`, `enabled`, `visibleIf`, `options[].value`):

  | Caso | Esperado |
  |---|---|
  | Todo "No" | `CONTINUE`, sin motivo |
  | `es_accesorio_o_aparato: "Sí"` | `AGENT` / `EXCLUDED` |
  | `lo_causo_algo_externo: "Sí"` | `AGENT` / `EXCLUDED` |
  | Solo `hay_que_romper_pared_o_piso: "Sí"` | `CONTINUE` |
  | Opción y respuesta "Si", regla "Sí" | `AGENT` / `EXCLUDED` |
  | Cuestionario `None` | `AGENT` / `CONFIG_ERROR` |
  | Falta en el cuestionario un `code` con regla | `AGENT` / `CONFIG_ERROR` y `logging.error` |
  | La respuesta que excluye no está entre las opciones | `AGENT` / `CONFIG_ERROR` y `logging.error` |
  | Falta la respuesta de una pregunta visible, obligatoria o con regla | `HomeRequestError` |
  | Falta la respuesta de una pregunta oculta por `visibleIf` | No es error |
  | `code` desconocido o valor fuera de opciones | `HomeRequestError` |

- [ ] **Step 3:** Ejecutar; falla por módulo inexistente.
- [ ] **Step 4:** Implementar. Comparar respuestas sin acentos, mayúsculas ni espacios extremos. Revisar configuración antes que respuestas. Preguntas con `enabled: false` se tratan como inexistentes. Los textos libres no se validan contra opciones.
- [ ] **Step 5:** `pytest ix/tests/non_auto` → 0 fallas. Proponer commit.

---

### Task 4: Agenda

**Files:**
- Create: `ix/apps/non_auto/home/scheduling.py`
- Test: `ix/tests/non_auto/test_scheduling.py`

**Interfaces:**
- Consumes: `HomeDecision`, `HomeReason` (tarea 3).
- Produces: `check_schedule(programado: str | None, fecha_programada: str | None, now: datetime) -> tuple[HomeDecision, str | None]`. El texto es la fecha en hora de México sin zona (`"2026-12-26T18:00:00"`), o `None` si es inmediata o se rechaza.

- [ ] **Step 1:** Pruebas con `now` = lunes 21 dic 2026, 10:00, México:

  | `programado`, `fecha_programada` | Esperado |
  |---|---|
  | `"NO"` o `None` | `CONTINUE`, `None` |
  | `"SI"`, `2026-12-26T18:00:00` (sábado) | `CONTINUE`, misma fecha |
  | `"SI"`, `2026-12-26T18:01:00` | `RETRY` / `SCHEDULE_NOT_ALLOWED` |
  | `"SI"`, `2026-12-22T08:59:00` | `RETRY` / `SCHEDULE_NOT_ALLOWED` |
  | `"SI"`, `2026-12-27T12:00:00` (domingo) | `RETRY` / `SCHEDULE_NOT_ALLOWED` |
  | `"SI"`, `2026-12-21T09:30:00` (pasada) | `RETRY` / `SCHEDULE_NOT_ALLOWED` |
  | `"SI"`, `2026-12-22T16:00:00Z` | `CONTINUE`, `2026-12-22T10:00:00` |
  | `"SI"`, sin fecha o ilegible | `RETRY` / `SCHEDULE_NOT_ALLOWED` |

- [ ] **Step 2:** Ejecutar; falla. Implementar con `config.K2_TIMEZONE` (fecha sin zona = México) y las constantes de día de `ix`.
- [ ] **Step 3:** `pytest ix/tests/non_auto/test_scheduling.py` → 0 fallas. Proponer commit.

---

### Task 5: Validación de póliza con los datos del cliente

**Files:**
- Create: `ix/apps/non_auto/home/policy_validation.py`
- Modify: `ix/tools/services/chubb_home_policy.py` (`validate_policy`, solo el `raise`)
- Test: `ix/tests/non_auto/test_policy_validation.py`

**Interfaces:**
- Consumes: `HomeDecision`, `HomeReason`, `HomeRequestError` (tarea 3).
- Produces: `validate_customer_policy(data: dict) -> HomeDecision`; `POLICY_STRATEGIES: dict[str, Callable[[dict], dict]]` con `"S6"` y `"CHUBBNET"`, que arman la entrada de `ChubbHomePolicy.validate_policy`.

- [ ] **Step 1:** Pruebas del cuerpo enviado a `Policy/Validate`, simulando la petición HTTP:
  - S6, `birth_date: "1995-06-12"`, `zip_code: " 06600 "` → `{"Policy": ..., "DayBorn": 12, "YearBorn": 1995, "ZipCode": "06600"}`.
  - Chubbnet → `{"Policy": ..., "InsuredId": "98765432", "Risk": 1, "ZipCode": "66220"}`, con lo que escribió el cliente.
- [ ] **Step 2:** Pruebas del resultado:

  | Caso | Esperado |
  |---|---|
  | `isSuccess: true` | `CONTINUE` |
  | `isSuccess: false`, o HTTP 400, 404, 422 | `RETRY` / `INVALID_DATA` |
  | `item_number` distinto de 1 en Chubbnet | `RETRY` / `INVALID_DATA`, sin llamar a Chubb |
  | HTTP 401, 403, 408, 429, 5xx, timeout o sin conexión | `RETRY` / `UPSTREAM_UNAVAILABLE` |
  | `policy_type` desconocido, dato faltante o `birth_date` ilegible | `HomeRequestError` |

- [ ] **Step 3:** Ejecutar; falla. Implementar. En el cliente, cambiar a `raise HTTPError(error_msg, response=response)` para conocer el código HTTP. Chubbnet pasa lo capturado como `insured.insuredNumber` e `insured.address.zipCode`; el método no cambia para quien ya lo usa.
- [ ] **Step 4:** Los logs nuevos llevan póliza enmascarada, sin CP, nacimiento ni número de asegurado.
- [ ] **Step 5:** `pytest ix/tests/non_auto` → 0 fallas. Proponer commit.

---

### Task 6: Facade y endpoints nuevos

**Files:**
- Create: `ix/apps/non_auto/home/{service,schemas,endpoints}.py`
- Modify: `ix/app.py` (importar los endpoints junto a `get_all_non_auto_cases`)
- Test: `ix/tests/non_auto/test_home_service.py`, `ix/tests/non_auto/test_home_endpoints.py`

**Interfaces:**
- Consumes: tareas 2 a 5; `resolve_internal_service_id("HOME", id, config.IS_PROD_ENV)`.
- Produces en `service.py`:
  ```python
  evaluate(service_id: int, answers: dict) -> HomeDecision
  validate_policy(data: dict) -> HomeDecision

  @dataclass(frozen=True)
  class CreationCheck:
      rejection: HomeDecision | None = None
      updates: dict = field(default_factory=dict)

  prepare_creation(data: dict, now: datetime) -> CreationCheck
  ```

- [ ] **Step 1: Pruebas de `validate_policy`.** Si la póliza no pasa, no se consulta cobertura. Después:

  | Respuesta de `review_home_coverage` | Esperado |
  |---|---|
  | Código 200 | `CONTINUE` |
  | `OPEN_CASE_RESPONSE` | `AGENT` / `OPEN_CASE` |
  | `CANNOT_VALIDATE_POLICY_RESPONSE` | `RETRY` / `UPSTREAM_UNAVAILABLE` |
  | Vencida, sin plan o sin cobertura | `AGENT` / `POLICY_NOT_ELIGIBLE` |

- [ ] **Step 2: Pruebas de `prepare_creation`.** `CreationCheck()` vacío para plomería, servicio sin definición, `meli_folio` o `folio`. En electricidad: sin `cuestionario` → `HomeRequestError`; excluida o mal agendada → `rejection`; correcta → `updates` con `questionnaire` (de `build_snapshot`) y, si agenda, `fecha_programada` normalizada.
- [ ] **Step 3: Pruebas de endpoints.** `POST /v2/wa/home/evaluate_exclusions` y `POST /v2/wa/home/validate_policy` responden `{"code": 200, "data": {"result": ..., "reason": ...}}`. `HomeRequestError` o servicio sin definición → `WebServiceError(400)`.
- [ ] **Step 4:** Ejecutar; falla. Implementar con los mismos `@wrappers.auth` y `@wrappers.only_for` que `create_home_assistance_case_from_wa`. En el schema, `answers` es `dict` con `valuesrules` de texto: `ApiValidator` descarta claves desconocidas en silencio.
- [ ] **Step 5:** `pytest ix/tests/non_auto` → 0 fallas; `python -c "import ix.app"` sin error de importación circular. Proponer commit.

---

### Task 7: Creación del caso, respuestas guardadas y descripción

**Files:**
- Create: `sql/non_auto_home_questionnaire.sql`
- Modify: `ix/models/non_auto_assistance_case.py`, `ix/whatsApp/schemas/schemas.py`
- Modify: `ix/whatsApp/endpoints/ticket_creation.py` (`create_home_assistance_case_from_wa`)
- Modify: `ix/whatsApp/utils/utils.py` (`create_home_assistance_case`)
- Modify: `ix/whatsApp/utils/non_auto_utils.py` (`create_non_auto_assistance_case`), `ix/svc/telasist/builders.py`
- Test: `ix/tests/non_auto/test_home_creation.py`, `ix/tests/non_auto/test_canonical_builder_home.py`

**Interfaces:**
- Consumes: `prepare_creation`, `CreationCheck` (tarea 6).
- Produces: `create_non_auto_assistance_case(..., questionnaire: dict | None = None)`; `data["ticket"]["descripcion"]`; columna `NonAutoAssistanceCase.questionnaire`.

- [ ] **Step 1: SQL** con su rollback en el mismo archivo. Se aplica **antes** de desplegar: el modelo consulta la columna.
  ```sql
  ALTER TABLE non_auto_assistance_case ADD COLUMN questionnaire JSON NULL;
  -- Rollback: ALTER TABLE non_auto_assistance_case DROP COLUMN questionnaire;
  ```
- [ ] **Step 2: Pruebas del endpoint.**
  - Electricidad excluida: no llama a `create_home_assistance_case`; responde `{"code": 400, "errors": "La solicitud requiere atención personalizada.", "data": {"assistanceCase": None, "result": "AGENT", "reason": "EXCLUDED"}}`. Para agenda, el texto es `"La fecha solicitada no está disponible."`.
  - Electricidad correcta: `questionnaire` llega a `create_non_auto_assistance_case` y el éxito sigue siendo `{"code": 200, "data": {"assistanceCase": <id>}}`.
  - Plomería y MELI con sus payloads actuales: `create_home_assistance_case` recibe los mismos datos que hoy.
- [ ] **Step 3: Pruebas de Telasist.** Electricidad con `"No hay luz en la cocina"` → `descripcionServicio` igual a ese texto y `tipoFalla == "Falla eléctrica"`. Con `"   "` o sin ella → mismo resultado que hoy. MELI la ignora.
- [ ] **Step 4:** Ejecutar; falla. Implementar. Schema: `cuestionario` (`dict` de textos) y `descripcion` (texto), opcionales y anulables. `prepare_creation` corre con el ID original, antes de traducirlo. Si no hay `comment`, `descripcion` también llena `member_comment`, para que el operador la vea.
- [ ] **Step 5:** `pytest ix/tests/non_auto ix/tests/test_telasist_units.py ix/tests/test_telasist_webhook_address.py` → 0 fallas. Proponer commit.

---

### Task 8: Aviso de proveedor asignado por servicio

**Files:**
- Modify: `ix/whatsApp/utils/non_auto_utils.py` (`send_non_auto_status_update`)
- Create: `sql/outbound_template_electrician.sql`
- Test: `ix/tests/non_auto/test_status_update.py`

**Interfaces:**
- Consumes: `get_definition_by_internal_id` (tarea 3) con `non_auto_case.service_type`.

- [ ] **Step 1:** Pruebas de la plantilla solicitada: plomería inmediata `plumber_immediate`, plomería programada `plumber_assignment`, electricidad inmediata `electrician_immediate`, electricidad programada `electrician_assignment`. Sin definición o sin plantilla activa → devuelve `None`, registra `logging.warning` y no llama a `send_template`.
- [ ] **Step 2:** Ejecutar; falla. Implementar: solo cambia la elección de plantilla; parámetros y envío quedan igual.
- [ ] **Step 3:** SQL con las dos filas y su rollback (`DELETE ... WHERE code IN (...)`). Se escribe cuando la tarea 0 dé los nombres aprobados; hasta entonces electricidad no avisa al cliente.
- [ ] **Step 4:** `pytest ix/tests/non_auto` → 0 fallas. Proponer commit.

**Riesgo:** si prod repite IDs, `get_definition_by_internal_id` devuelve `None` y **plomería dejaría de avisar**. Por eso esta tarea no se libera sin los IDs verificados.

---

### Task 9: Prueba completa y liberación

- [ ] **Step 1:** Comparar `pytest ix/tests` contra `origin/dev`: ninguna falla nueva. Las pruebas que requieren BD se reportan aparte.
- [ ] **Step 2:** En dev, capturar, publicar y asignar el cuestionario de electricidad. Comprobar que los `code` generados son los de la tarea 3; si no, corregir el texto de la pregunta, no la regla.
- [ ] **Step 3:** Colección Bruno con la skill `k2-bruno`: exclusión sí y no, póliza S6 y Chubbnet, creación inmediata, programada y en domingo, y plomería con su payload actual.
- [ ] **Step 4:** Matriz con la skill `k2-qa` y actualizar `docs/tareas/whatsapp-non-auto-hogar.md`.
- [ ] **Step 5:** Orden de liberación: SQL → cuestionario publicado y asignado → K2 → opción en el menú de Blip. Para revertir, ocultar la opción en Blip.
