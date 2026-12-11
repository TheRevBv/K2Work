# CDSNB-427 · Remplazo de teléfono de atención de auto relevo por correo electrónico
- Rama: `feat/CDSNB-427-correo-contacto` · Repo: micrositio-autorelevo
- Padre: CDSNB-23 (2026_058P Micrositio Auto Relevo) · Prioridad: Alta · Autor: Dana (Danna Domínguez) · Fecha dev: 3/12/2026

## Requerimiento
- Como cliente de auto relevo quiero un medio de comunicación para cuando tenga dificultades con mi servicio.
- El micrositio muestra el número de atención 811 423 9106; se pidió reemplazarlo por un correo donde los operadores darán seguimiento (si todo se atiende por llamada no se aprovecha el micrositio).
- CA-01: en cada apartado del micrositio donde se agregó el número de atención, cambiarlo por el correo de auto relevo.
- Insumo: `autosustituto@chubbservicios.com`.

## Hallazgos
- 2026-12-08: el número está escrito a mano en 10 lugares (9 componentes), sin constante compartida:
  - `features/auth/login/login.component.ts` ("¿Necesitas ayuda? Llámanos al", `.lf-phone`)
  - `features/auth/bienvenida/bienvenida.component.ts` ("Comunícate al", `.bvc-phone`)
  - `features/auth/canal-verificacion/canal-verificacion.component.ts` (texto plano "comunícate al teléfono")
  - `features/solicitud/en-espera/en-espera.component.ts` ("¿Tienes dudas? Llámanos al", `.ep-phone`)
  - `features/estado/sucursal/sucursal.component.ts` ("Comunícate al", `.su-phone`; además "Comunícate al número de abajo" sin sucursales)
  - `features/estado/motivo-rechazo/motivo-rechazo.component.ts` (`.mr-phone`)
  - `features/estado/solicitud-no-autorizada/solicitud-no-autorizada.component.ts` (`.sna-help a`)
  - `shared/components/sidebar-layout/sidebar-layout.component.ts` ("Si desea cancelar su proceso por favor llame al", texto plano)
  - `shared/components/app-footer/app-footer.component.ts` (enlace `tel:` + ya existía `mailto:` con el mismo correo como "Contáctanos")
- K2-Full-Portal no contiene el número: el cambio es solo del micrositio.
- Ningún `.spec.ts` referencia el número.

## Cambios
- `shared/constants/contacto.ts` (nuevo) + `index.ts`: constante `CONTACTO_AUTORELEVO` (`email`, `mailto`), única fuente del contacto.
- `shared/components/contacto-email/` (nuevo): `<app-contacto-email>` (OnPush, `inverso = input(false)` para fondos oscuros) + spec. Único estilo del enlace.
- 8 componentes (login, bienvenida, canal-verificacion, en-espera, sucursal, motivo-rechazo, solicitud-no-autorizada, sidebar-layout): texto "Escríbenos a" (sidebar "escríbanos") + `<app-contacto-email />`; se borró el CSS duplicado del enlace (`*-phone`, `.sna-help a`). Sidebar usa `[inverso]="true"`.
- `solicitud-no-autorizada`: el enlace pasa de `#0b4dbb` 700 al estilo común (`--c-secondary` 600).
- `app-footer`: se quitó el enlace `tel:`; "Contáctanos" usa la constante.
- `sucursal`: "Comunícate al número de abajo" → "Escríbenos al correo de abajo".

## Pruebas
- 2026-12-08: `grep 8114239106|811 423 9106|tel:` sin resultados en `autorelevo/src`.
- jest: spec nuevo de `contacto-email` pasa (2 tests). 2 suites / 1 test fallan igual en `origin/dev` sin el cambio (`environment.test.ts`, `app.spec.ts`), preexistente.
- `tsc --noEmit`: único error preexistente `@chubb/ui-components/cb-select-choice` en `captura-info` (no tocado).
- Pendiente: revisión visual de las 9 pantallas, sobre todo en móvil.

## Pendientes
- 2026-12-08: aplicado en la VDI por patch y mergeado a `dev` del repo corporativo. `2731123` subido a `origin/dev` (GitHub personal); rama local borrada.
- Confirmar con Dana los textos ("Escríbenos a…") si hay redacción oficial.
