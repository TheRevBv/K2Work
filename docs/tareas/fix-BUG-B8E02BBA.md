# BUG-B8E02BBA — Quitar validación de días disponibles

- Proyecto: Micrositio Autorelevo (admin K2 `relevo-car`, paso Seguimiento) · SIT · Media
- Reporta: QA (01/12/2026). Rama: `fix/BUG-B8E02BBA` en K2-Full-Portal desde `origin/dev`.

## Problema
Al guardar "Total días efectivos de uso" (p. ej. 20) sale "Error al guardar información": se validaba contra
los días disponibles de la póliza (`eventos_restantes + reservados`). Esperado: error solo si días > 20.

## Dónde estaba la validación
- `auto_relevo_events_manager.py` · `settle()` → días efectivos > disponibles.
- `auto_relevo_boleta_service.py` · `_validate_dias_reservados()` → journey y días de uso > disponibles.
- Admin: `follow-up-data-form` y `assignment-data-form` → `Validators.max(dias_disponibles)`.

## Fix
- Regla única `AutoRelevoEventsManager.validate_max_dias()` (tope `DIAS_MAXIMOS_AUTORELEVO = 20`), usada al crear,
  al guardar journey/días de uso y en `settle`. Se renombra `_validate_dias_reservados` → `_validate_tope_dias`.
- El conteo de eventos por póliza se sigue llevando; solo deja de bloquear. `restante_dias` se guarda con piso 0.
- Admin: constante `DIAS_MAXIMOS_AUTORELEVO` en `relevo_ticket_form.model.ts`; ambos formularios validan `max(20)`.

## Pruebas
- 20 días → guarda. 21 → "Los días no pueden exceder el máximo permitido de 20 días." (front) / 400 (API).
- Póliza con pocos días restantes y captura ≤ 20 → guarda; días restantes se muestran en 0.
