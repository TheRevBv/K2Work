-- Solo lectura. bin/k2-sql dev -e "$(cat datos/whatsapp-non-auto-hogar/verificar.sql)"; cambiar 0 por el case_id
SELECT assistance_case_id, service_type, programmed, fecha_programada, provider_dispatch_status, provider_folio, meli_folio
FROM non_auto_assistance_case WHERE assistance_case_id = 0;
SELECT form_id, service_id, source, answers, created_by, created_at FROM assistance_questionnaire_response WHERE assistance_case_id = 0;
SELECT id, member_comment FROM assistance_case WHERE id = 0;
SELECT assistance_case_id, folio_telasist, status, fecha_programada FROM assistance_case_telasist_link WHERE assistance_case_id = 0;
SELECT JSON_UNQUOTE(JSON_EXTRACT(request_payload, '$.detalleServicio.descripcionServicio')) AS descripcion,
       JSON_UNQUOTE(JSON_EXTRACT(request_payload, '$.detalleServicio.tipoFalla')) AS tipo_falla,
       JSON_UNQUOTE(JSON_EXTRACT(request_payload, '$.detalleServicio.lugarFalla')) AS lugar,
       JSON_UNQUOTE(JSON_EXTRACT(request_payload, '$.datosServicio.fechaProgramado')) AS fecha_enviada
FROM non_auto_assistance_case WHERE assistance_case_id = 0;
