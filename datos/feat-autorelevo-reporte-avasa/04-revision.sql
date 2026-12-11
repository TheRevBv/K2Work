-- Revisión de la carga AVASA (solo lectura)

-- 1. Estructura
SHOW CREATE TABLE autorelevo_contrato_renta;

-- 2. Totales generales
SELECT COUNT(*) AS registros,
       COUNT(DISTINCT contract_number) AS contratos_unicos,
       SUM(numero_reserva IS NULL) AS sin_reserva,
       SUM(siniestro_folio IS NULL) AS sin_siniestro,
       SUM(total_contrato) AS total_contrato,
       SUM(voucher_total) AS total_voucher
FROM autorelevo_contrato_renta
WHERE active_record = 1;

-- 3. Reservas repetidas
SELECT numero_reserva, COUNT(*) AS veces, GROUP_CONCAT(contract_number) AS contratos
FROM autorelevo_contrato_renta
WHERE numero_reserva IS NOT NULL AND active_record = 1
GROUP BY numero_reserva
HAVING COUNT(*) > 1;

-- 4. Diferencias entre total del contrato y voucher
SELECT contract_number, numero_reserva, siniestro_folio, dias_renta,
       total_contrato, voucher_total, total_contrato - voucher_total AS diferencia
FROM autorelevo_contrato_renta
WHERE total_contrato <> voucher_total AND active_record = 1
ORDER BY ABS(total_contrato - voucher_total) DESC;

-- 5. Valores sospechosos
SELECT *
FROM autorelevo_contrato_renta
WHERE active_record = 1
  AND (dias_renta <= 0 OR total_contrato <= 0 OR voucher_total <= 0);
