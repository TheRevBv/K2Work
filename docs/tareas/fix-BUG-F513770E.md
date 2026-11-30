# BUG-F513770E — Permite selección del mismo día y fin

Micrositio Autorelevo, paso 4 (Selección de vehículo). Rama `fix/BUG-F513770E` en micrositio-autorelevo-real, creada desde origin/dev.

## Causa
- `seleccion-vehiculo.component.ts` validaba `fechaFin < fechaInicio`, así que aceptaba el mismo día. El `[min]` de fecha fin era `fechaInicio`.
- `rangoFechasInvalido` y `rangoDiasExcedido` eran `computed()` sobre strings que no son signals: se calculaban una vez y la advertencia inline nunca aparecía.

## Fix
- La fecha fin debe ser posterior a la de inicio (`<=` en la validación y `minFechaFin()` = inicio + 1 día).
- Las dos validaciones pasan de `computed()` a funciones, como `maxFechaFin`.
- Nuevo mensaje: "La fecha de fin debe ser posterior a la fecha de inicio."

## Patches (datos/BUG-F513770E, se aplican en orden sobre origin/dev)
1. `01-fix-fecha-fin.patch`: solo el fix.
2. `02-mejoras-signals-fechas.patch`: `fechaInicio`, `fechaFin` y `hora` pasan a signals con `computed()`; nuevo `core/utils/fechas.ts` (`formatLocalDate`, `addDays`, `diasInclusivos`) con spec; mensajes en las constantes `MSG_FIN_POSTERIOR` y `MSG_MAX_DIAS`.
No se separó el template a `.html`/`.scss`: los 24 componentes del micrositio usan template inline.

### Regenerado contra la VDI (2026-11-30)
La VDI (rama `CDSEBAU-39-fix-BUG-F513770E`, ya con el 01) trae `horaMinimaMismoDiaInvalida`, que no está en origin/dev. El 02 se regeneró sobre esa versión: la validación de hora lee los signals y sigue como función (depende de la hora actual), y `formatLocalTime` se movió a `core/utils/fechas.ts`.
