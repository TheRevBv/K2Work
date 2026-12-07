# CDSNB-428 Visualización de datos del asegurado por inciso
- Rama: por crear desde `origin/dev` · Repos: micrositio-autorelevo y K2-Full-Portal
- Padre: CDSNB-23 (2026_058P Micrositio Autorelevo) · Prioridad de la HU: Alta · Estado: Nuevo

## Requerimiento
Como operador de auto relevo, visualizar y consultar los datos de los asegurados a nivel inciso, no a nivel póliza, para identificar el inciso de cada servicio.

- Contexto: una póliza con muchos incisos muestra la misma información para todos, al consultar y al registrar.
- Alcance: mostrar la información del asegurado y del servicio a nivel inciso.
- Supuesto: hay un identificador único de inciso por vehículo dentro de la póliza.
- CA-01: al consultar o registrar un servicio, mostrar la información del inciso correcto y no solo de la póliza.
- CA-02: con varios incisos, permitir diferenciar el servicio de cada uno.

## Hallazgos
2026-12-04, lectura de `origin/dev` en ambos repos (sin reproducir: dev sin ruta de red y perfil `local` sin configurar):

Backend (`apiserver/ix`)
- `auto_relevo_boleta_service.py:1127` `_filter_by_policy` y `:1143` `_find_open_ticket` descartan el inciso: la consulta devuelve el último folio de la póliza y un folio abierto de un inciso bloquea (409) a los demás.
- `auto_relevo_boleta_service.py:190` `search_sinister`: un siniestro ya guardado en K2 se valida solo por clave y número, sin `Sinister.policy_incised`. La rama de Chubb sí valida inciso (`_matches_policy`).
- `autorelevo_sinister` no tiene columna de inciso. El inciso queda en `autorelevo_events_count.inciso`, ligado al folio por `autorelevo_event.autorelevo_sinister_id`. Los folios sin evento no tienen inciso recuperable por esa vía.
- `autorelevo_auth.py` `autorelevo_login`: valida póliza + inciso + asegurado, pero nombre, contacto y dirección salen de `Policy/Detail`, que solo recibe la póliza. El plan junta las coberturas de todos los `risks`.
- `autorelevo_policy.py:88` `get_policy_info` (`Policy/SubstituteExp`, por inciso) ya existe y el login no lo usa.

Micrositio (`autorelevo/src/app`)
- Consultan sin inciso: `otp.component.ts:507`, `estado-solicitud.component.ts:414`, `captura-info.component.ts:460`.
- `solicitud.service.ts:64` reinicia el estado solo al cambiar la póliza: al cambiar de inciso en la misma pestaña se conserva el folio anterior.
- La barra lateral y «Datos del asegurado» de `estado-solicitud` muestran la póliza sin inciso. Los encabezados muestran el inciso de la sesión, no el del folio.

## Cambios
Ninguno todavía.

## Pruebas
Pendientes.

## Pendientes
- Confirmar el origen de los datos del asegurado por inciso (Chubb `SubstituteExp` o `Policy/Detail`).
- Obtener una respuesta real de `Policy/Detail` con varios incisos: falta saber qué campo de `risks[]` lleva el número.
- Contar en dev los folios sin evento o con inciso vacío.
- Confirmar si el admin de K2 (listado, reporte, correos) entra en el alcance.

## Análisis del origen de los datos por inciso (2026-12-04)

Lectura de código en `origin/dev`; sin respuesta real de una póliza con varios incisos.

- `Policy/SubstituteExp` (póliza + inciso): el código que consume la búsqueda por póliza lee nombre, vehículo (`DescripcionVehiculo`, `Marca`, `Tipo`, `Modelo`, `NumeroSerie`, `Placas`) y agrupación (`whatsApp/utils/utils.py` `change_keys_for_chubb_and_k2`). No se encontró evidencia de que traiga teléfono, correo ni dirección.
- `TelefonoTitular` / `CorreoTitular` los arma K2 desde el siniestro (`assistancechubb.py:200-201`, `detailClaims`), no desde `SubstituteExp`. Solo existen si hay siniestro.
- `Policy/Detail` (solo póliza): trae `insured.phoneNumber`, `insured.email`, `insured.address` y `risks[].coverages[].policyCoverage`. El contacto es un solo `insured` para toda la póliza.
- `Policy/Validate` valida póliza + inciso + asegurado; K2 solo usa `isSuccess`.
- `SubstituteExp` devolvió campos null en SIT en octubre para algunas pólizas; `get_policy_data` lanza error si `Poliza` es null. No debe bloquear el login.
- El 400 de `NumeroInciso` en bug-2d674b04 fue por mandar `""`; `"1"` sí funciona.

Propuesta: nombre y vehículo de `SubstituteExp`; OTP, contacto y dirección de `Policy/Detail`; plan del `risk` del inciso.

## Sincronización de bases (2026-12-04)

Rama `CDSEBAU-428-CDSNB` en ambos repos, creada desde `dev` local. Sin push.

- Micrositio: `dev` = código corporativo `32f3dc1` (ZIP de la VDI), salvo `project.json`, que conserva `local-shims`.
- K2: versión `micrositio-autorelevo` (default, morfeo-dev, 2026-12-04 12:01 CST, 100 % del tráfico, revisión corporativa `924c3b5e`). 995 archivos con SHA1 verificado; se omitió `static/`.
  - Se tomó: tope de 20 días (BUG-B8E02BBA), estado/municipio de entrega al crear folio, no concesionados (AHIO), `assistancecases.py`, `generatereport.py` y reconsulta por NumSerie en `chubb_policy.py`.
  - No se tomó, porque `dev` va adelante: `MotivoServicio` en el detalle y `AUTORELEVO_MIN_HORAS_SINIESTRO`. Tampoco YAML ni `cron.yaml`.
  - Pruebas `auto_relevo`, `ahio`, `automatic_closing`: 201 pasan, 6 fallan por las pruebas (4 sin `state_id` en el caso simulado, 2 sin contexto Flask).
- `ChubbPolicy.get_policy_data` ahora puede devolver otra póliza (misma serie) si la consultada no está vigente: al usar `SubstituteExp` por inciso hay que validar que `Poliza` y `NumeroInciso` coincidan.
- Descargas de Google desde esta máquina: IPv6 se cuelga; forzar IPv4.

## 2026-12-04: filtros por inciso (sin commit)

- Decisión: opción B. Al pedir un inciso, los folios sin inciso guardado no se listan ni bloquean; `PREFIJO|NUMERO` se comporta igual que antes.
- Micrositio: `AuthService.polizaConInciso` es la única fuente de la póliza K2 en OTP, estado, captura, siniestro y servicio.
- K2 (`auto_relevo_boleta_service.py`): `_policy_conditions` filtra con EXISTS sobre `autorelevo_event` + `autorelevo_events_count.inciso`; lo usan `_filter_by_policy`, `_find_open_ticket` y `_filter_by_generic`. `search_sinister` compara `Sinister.policy_incised`. `create_ticket` guarda el inciso solicitado.
- Pruebas K2: 63 pasan (`ix/tests/auto_relevo` y `test_autorelevo_policy.py`), incluidas filas en SQLite. Sin probar contra MySQL ni Chubb.
- Pendiente: formato real del inciso en BD (`1` o `01`), login híbrido (nombre y vehículo) y plan por inciso.

### Datos de dev (2026-12-04, Cloud SQL Studio)

- 637 folios, ninguno abierto: 585 sin inciso y 52 con inciso.
- `autorelevo_events_count`: 3 registros, todos con inciso `1`. No hay folios de otro inciso para probar CA-02.
- `sinister.policy_incised`: 463 con `1`, 53 vacíos o nulos, 7 con otros números y 2 con texto (`as`, `a`). Ningún valor con ceros a la izquierda.
- Cloud SQL Studio sí conecta a `morfeo-dev-db`; el proxy local no.

## 2026-12-04: login por inciso (sin commit)

- Commits locales de los filtros: micrositio `7e14fac`, K2 `63131526`.
- K2: `get_policy_info` usa `_query_policy` (una consulta, sin sustituir por número de serie) y verifica póliza e inciso. El login toma de ahí nombre y `vehiculo`; si falla, usa el nombre de la póliza y `vehiculo: ""`.
- Micrositio: `AuthSession.vehiculo`, visible en la barra lateral y en «Datos del asegurado».
- `_parse_policy_parts` quita ceros a la izquierda del inciso: Chubb acepta `01` como `1` en el login.
- Liberación: crear las tablas de eventos antes del backend y contar los folios abiertos en prod (no tendrán inciso).

### Bruno

- `bruno/Autorelevo/Incisos (CDSNB-428)`: login por inciso y filtros de folios (no crea folios).
- `bruno/Chubb SIT — Hogar API (directo)/Incisos (CDSNB-428)`: `Policy/Detail` de flotilla y `SubstituteExp` incisos 1 y 2; la consola imprime un resumen sin datos del asegurado.

## Pólizas con varios incisos en dev (2026-12-07)

Consultadas en Cloud SQL Studio (`morfeo_dev_db`), porque el proxy no levantó.

- `insurance_policy` (inciso = `certificate`), sponsor 137: `AB12345678` (1111, 1234, 4646), `A123456789` (0000, 1111, 123), `A123456798` (1234, 1237), `AB1234567` (1234, 27). Parecen datos de prueba capturados a mano.
- `autorelevo_events_count`: ninguna póliza con más de un inciso.
- El sponsor 137 de K2 dev es **HDI**, no Chubb: esas pólizas no sirven para el flujo de Chubb.
- Base de pruebas de Chubb (DBeaver "sql pruebas chubb", `ABASeguros`, `EMISION.POLIZA` + `EMISION.INCISO`), vigentes y con más de un inciso. Candidatas: CE 50009922 (2), BE 43134602 (3), BE 43134587 (3), GJ 42011019 (3), CE 50009748 (5), M9 39707170 (2). Pendiente: confirmarlas en Chubb SIT (Bruno, Policy Detail flotilla).
- Incisos confirmados en `EMISION.INCISO` (columna `NumeroInciso`): BE 43134602 → 1, 2, 3 · BE 43134587 → 1, 2, 3 · CE 50009922 → 1, 2.
- Series (`INCISO.NumeroSerie`, datos de prueba): 43134602 → 1 `5TEWM72N14Z374042`, 2 `4T4BF1FK9DR212174`, 3 `1GNLVEED6AS172764` · 43134587 → 1 `NZ86HXP3RN12LCWJR`, 2 `D0RWGTCYBMZ6DGFHW`, 3 `JTRMK4WNAMEYX9DKM` · 50009922 → 1 `KNAFA1249T5269034`, 2 `JYACE03C1YA867462`.
- `CLAVEID` viene con espacio al final (`"BE "`): el prefijo hay que normalizarlo con trim antes de armar la llave.
- 43134602 y 50009922 tienen el mismo `PropietarioId`: sirven para probar dos pólizas de un mismo asegurado.
- Login de BE 43134602: `numAsegurado` = 14262053 (`POLIZA.ASEGURADOID`, igual al `PropietarioId` de los 3 incisos).
- BE 43134602 existe en Chubb SIT, pero el login responde 400 "no cuenta con las coberturas de autorelevo" (`_detect_autorelevo_plan` no halla PLUS/PLUS_PREMIUM).
- Flotillas vigentes con la cobertura 393 en varios incisos: IN 39000958 (3, asegurado 54482), IN 39000963 (2, 54482), LL 46100473 (3, 18763047), LL 46100101 (2, 18763047), CE 50002402 (3, 13512274). Bruno queda con IN 39000958.
- IN 39000958: incisos con cobertura 393 = 31, 32, 33. Bruno: inciso_a 31, inciso_b 32 (SubstituteExp también).
- IN 39000958 existe en SIT, pero el login responde 422 "sin teléfono ni email" (asegurado 54482).
- Incisos con 393: CE 43039760 → 1-6 (18670268) · BE 43121257 → 1-5 (18645334) · LL 46100473 → 1-3 (18763047) · CE 50002402 → 1-3 (13512274). Bruno queda con LL 46100473, incisos 1 y 2.
- Policy/Detail en Chubb SIT (2026-12-07): la cobertura 393 de la base de pruebas NO equivale a "AUTO RELEVO PLUS CDS" en SIT (LL 46100473 y BE 43134602 no la traen). Con AUTO RELEVO PLUS CDS en todos sus riesgos y con contacto: BE 43121257 (5, tel), GJ 42007488 (5, tel+email), CE 50008193 (10, tel+email), CE 43039760 (12, tel+email), CE 50002402 / QL 39000089 / G5 99039128 / CE 43040608 (3, email). LL 46100104 solo en 2 de 5 riesgos: sirve para el caso inciso sin cobertura. IN 39000958 tiene autorelevo pero sin contacto.
- Bruno queda con BE 43121257 (incisos 1 y 2, asegurado 18645334).
- Línea base en dev sin el cambio (bru CLI, 2026-12-07): Policy Detail BE43121257 → AUTO RELEVO PLUS CDS en los riesgos 1-5. Login inciso 1 y 2 → 200 OK; la respuesta no trae `vehiculo` ni nada por inciso (fallan las aserciones de vehículo, esperado sin el cambio).
- Ojo: el login de dev devuelve `telefono` y `email` sin enmascarar junto a los `_masked`.
- Con el cambio desplegado en dev (bru CLI, 2026-12-07, BE 43121257 incisos 1 y 2): login 200 en ambos y ya devuelve `vehiculo` (PLUS). Los dos incisos traen el mismo vehículo, pero no es error: SubstituteExp en SIT devuelve la misma `DescripcionVehiculo` para los incisos 1 y 2 (flotilla de un solo modelo). La póliza aún no tiene folios: las 4 consultas responden 400 "Sin resultados", así que el filtro por inciso no se ha ejercitado. Falta crear un folio con el inciso 1 y repetir.
- 502 "K2 Portal auth failed" en `/k2-auth/token` (micrositio web, 12:41): la versión `20261207t123112` se desplegó con `K2_PORTAL_TARGET` sin `https://`, así que el `fetch` del server truena. La `20261207t124623` (12:47, 100 % del tráfico) ya trae la URL completa y el endpoint responde 200. Antes (`20261202t123035`) apuntaba a `https://dev.k2web.online`.
- Sin siniestros para las pólizas de prueba: "Avería mecánica" no pide siniestro (`search-event?solo_venta=true`, solo valida vigencia), así que sirve para crear el folio del inciso 1.
- gcloud desde Linux: IPv6 se cuelga hacia GCP; usar el wrapper con `CLOUDSDK_PYTHON_SITEPACKAGES=1` + `sitecustomize` que fuerza `AF_INET`.
