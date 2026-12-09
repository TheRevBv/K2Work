-- CDSEBAU-39 · Datos de la reservación AVASA para el voucher PDF de autorelevo
-- Tabla: boleta_informativa (1:1 con la reservación; ya guarda numero_reservacion y fecha_entrega_vehiculo)
-- Columnas nullable: los registros existentes no se tocan.

-- ── Cambios ────────────────────────────────────────────────────────────────
ALTER TABLE boleta_informativa
  ADD COLUMN fecha_devolucion_vehiculo  DATETIME     NULL AFTER fecha_entrega_vehiculo,
  ADD COLUMN sucursal_entrega_id        VARCHAR(50)  NULL AFTER municipio_entrega_id,
  ADD COLUMN sucursal_entrega_nombre    VARCHAR(150) NULL AFTER sucursal_entrega_id,
  ADD COLUMN sucursal_entrega_direccion VARCHAR(255) NULL AFTER sucursal_entrega_nombre,
  ADD COLUMN sucursal_entrega_telefono  VARCHAR(30)  NULL AFTER sucursal_entrega_direccion;

-- Verificación
SELECT column_name, column_type, is_nullable
FROM information_schema.columns
WHERE table_schema = DATABASE()
  AND table_name = 'boleta_informativa'
  AND column_name IN ('fecha_devolucion_vehiculo', 'sucursal_entrega_id', 'sucursal_entrega_nombre',
                      'sucursal_entrega_direccion', 'sucursal_entrega_telefono');

-- ── Rollback ───────────────────────────────────────────────────────────────
-- ALTER TABLE boleta_informativa
--   DROP COLUMN fecha_devolucion_vehiculo,
--   DROP COLUMN sucursal_entrega_id,
--   DROP COLUMN sucursal_entrega_nombre,
--   DROP COLUMN sucursal_entrega_direccion,
--   DROP COLUMN sucursal_entrega_telefono;
