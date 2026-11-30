# BUG-3A6E6FF3 — Hover de botón "Cerrar sesión" oculta texto

Micrositio Autorelevo, header (`shared/components/app-header`).

## Causa
En `styles.scss`, el hover de `.cb-button` pone `background: var(--c-btn-primary-hover)` (#1A1A1A, pensado para el botón primario) y también lo heredan los ghost. El hover de `.cb-button--ghost` solo cambia el texto a `--c-text` (#222): texto oscuro sobre fondo oscuro. No es la librería Chubb: su ghost en hover solo subraya (revisado `_cb-button.scss` de la VDI).
Afecta a todos los ghost sin `*-ghost-invert`: Cerrar sesión (header), Reenviar código (OTP), Guardar progreso (sidebar), Reintentar (sucursal).

## Fix
`.cb-button--ghost:hover` agrega `background: transparent`. `cb-ghost-invert` sigue ganando por especificidad.
Patch: `datos/BUG-3A6E6FF3/01-hover-cerrar-sesion.patch` (solo `styles.scss`).
