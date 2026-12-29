-- Solo lectura. Condiciones previas del ambiente.
SELECT code, provider_service_id, qa_service_id, prod_service_id, is_active FROM service_id_map WHERE domain = 'HOME';
SHOW TABLES LIKE 'assistance_questionnaire_response';
SELECT sm.code AS servicio, f.id AS form_id, f.status, ff.code, ff.label, ff.type_field, ff.required, ff.enabled, ff.is_hidden,
       GROUP_CONCAT(o.value ORDER BY o.display_order SEPARATOR ' | ') AS opciones
FROM service_id_map sm
JOIN dynamic_form_services fs ON fs.service_id = sm.qa_service_id AND fs.deleted_at IS NULL
JOIN dynamic_forms f ON f.id = fs.form_id AND f.deleted_at IS NULL
JOIN form_tabs t ON t.form_id = f.id AND t.deleted_at IS NULL
JOIN form_fields ff ON ff.tab_id = t.id AND ff.deleted_at IS NULL
LEFT JOIN field_options o ON o.field_id = ff.id AND o.deleted_at IS NULL
WHERE sm.domain = 'HOME' AND sm.is_active = 1
GROUP BY sm.code, f.id, f.status, ff.id, ff.code, ff.label, ff.type_field, ff.required, ff.enabled, ff.is_hidden, ff.k2_order
ORDER BY sm.code, ff.k2_order;
SELECT code, blip_template, active FROM outbound_template_configs
WHERE code IN ('plumber_immediate', 'plumber_assignment', 'electrician_immediate', 'electrician_assignment');
