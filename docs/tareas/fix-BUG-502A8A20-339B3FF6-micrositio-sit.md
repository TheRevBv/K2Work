# Bugs SIT micrositio autorelevo (BugTracker CDS)

Repo: `micrositio-autorelevo-real` · reportó Ian Carlos Téllez · 10 dic 2026 · prioridad Media.

## BUG-502A8A20 · Deshabilitar edición de Nombre(s) y Apellidos

- Rama `fix/BUG-502A8A20` desde `origin/dev`.
- `features/solicitud/captura-info/captura-info.component.ts`: controles `nombres`, `primerApellido`, `segundoApellido` precargados de la sesión pero editables.
- Fix: controles deshabilitados + `onSubmit` lee `form.getRawValue()` (con `form.value` se perderían nombre y apellidos en `actualizarContacto`).
- Pendiente de definir: qué hacer si la póliza trae nombre vacío.

## BUG-339B3FF6 · Bloquear avance si estado/municipio no tiene sucursales

### Flujo rastreado
1. `captura-info`: el checkbox `otraUbicacion` deja elegir `estadoEntrega`/`municipioEntrega` (IDs del catálogo K2 `getEstados`/`getMunicipios`, `K2CatalogoUbicacion {value,label}`).
2. Se crea el ticket en K2; la boleta guarda `estado_entrega`/`municipio_entrega` como **texto** (`k2-api.service.ts:569`).
3. `/estado` redirige a `/estado/sucursal` mientras el folio espera sucursal.
4. `sucursal.component.ts#cargarSucursales` → `AvasaApiService.getSucursales(folioId, municipio, estado)` (`avasa-api.service.ts:181`):
   - `folioId` **no se usa** (`_folioId`).
   - `GET /avasa/{version}/locations/?country=MX&search=<municipio>`; si da 0, reintenta con `search=<estado>`.
   - `/avasa` es el proxy de `deploy/server.js` (inyecta `X-Api-Key`); no pasa por K2.
5. Botón Continuar: `[disabled]="sucursales().length > 1 && !selectedSucursalId"` → con **0 sucursales queda habilitado** y `continuar()` navega a `/solicitud/vehiculo` sin sucursal.
6. Regresar en sucursal cierra la sesión → no hay forma de cambiar estado/municipio una vez creado el folio.

### Propuesta
- Capa 1 (sucursal): deshabilitar Continuar con 0 sucursales y guarda en `continuar()` (no navegar sin sucursal).
- Capa 2 (captura-info): al elegir municipio de entrega, consultar `getSucursales('', municipio.label, estado.label)` (no requiere folio) y bloquear avanzar con mensaje si viene vacío. Extraer la consulta a un método/servicio reutilizable (la búsqueda municipio→estado ya existe).
- **Decisión (Jeffrey Mikel, Teams 11 dic 2026 12:00):** si la ubicación de la póliza no tiene sucursales, pedir al usuario que elija una ubicación con sucursales. Es decir: validar en "Continuar" del paso 1 la ubicación efectiva (entrega si `otraUbicacion`, si no la de la póliza); sin sucursales → no avanzar, marcar `otraUbicacion` y mostrar mensaje para elegir estado/municipio con sucursales.
- Ojo: en `dev` no está el filtro Hertz de `review/CDSEBAU-39-pdf`; al mergear, la lista puede reducirse y más ubicaciones quedarían en 0.
