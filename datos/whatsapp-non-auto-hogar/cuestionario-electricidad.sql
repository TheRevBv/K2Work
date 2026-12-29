-- MODIFICA DATOS. Crea, publica y asigna el cuestionario de Electricidad (servicio 455, dev).
-- Se puede repetir: si el servicio ya tiene cuestionario o este ya se publicó, no cambia nada.
-- En prod el ID del servicio es otro: cambiar los cuatro 455.

INSERT INTO dynamic_forms (name, description, module_id, track_close, track_cancel, track_general_status, status)
SELECT 'Hogar - Electricidad', 'Exclusiones de electricidad para WhatsApp', m.id, 0, 0, 0, 'Draft'
FROM (SELECT MIN(id) AS id FROM dynamic_module WHERE name = 'Cuestionarios') m
WHERE m.id IS NOT NULL
  AND EXISTS (SELECT 1 FROM assistance_service WHERE id = 455)
  AND NOT EXISTS (SELECT 1 FROM dynamic_form_services WHERE service_id = 455 AND deleted_at IS NULL)
  AND NOT EXISTS (SELECT 1 FROM dynamic_forms WHERE name = 'Hogar - Electricidad' AND deleted_at IS NULL);

INSERT INTO form_tabs (form_id, title, icon, show_tab_title_in_form, allow_partial_save)
SELECT f.id, 'Electricidad', '', 1, 0
FROM dynamic_forms f
WHERE f.name = 'Hogar - Electricidad' AND f.status = 'Draft' AND f.deleted_at IS NULL
  AND NOT EXISTS (SELECT 1 FROM form_tabs t WHERE t.form_id = f.id AND t.deleted_at IS NULL);

INSERT INTO form_fields (tab_id, label, code, type_field, required, enabled, is_hidden, k2_order, track_changes)
SELECT t.id, q.label, q.code, 'Selection', 1, 1, 0, q.k2_order, 0
FROM dynamic_forms f
JOIN form_tabs t ON t.form_id = f.id AND t.deleted_at IS NULL
CROSS JOIN (
  SELECT 1 AS k2_order, '¿Es accesorio o aparato?' AS label, 'es_accesorio_o_aparato' AS code
  UNION ALL SELECT 2, '¿Hay que romper pared o piso?', 'hay_que_romper_pared_o_piso'
  UNION ALL SELECT 3, '¿Lo causó algo externo?', 'lo_causo_algo_externo'
) q
WHERE f.name = 'Hogar - Electricidad' AND f.status = 'Draft' AND f.deleted_at IS NULL
  AND NOT EXISTS (SELECT 1 FROM form_fields ff WHERE ff.tab_id = t.id AND ff.deleted_at IS NULL)
ORDER BY q.k2_order;

INSERT INTO field_options (field_id, label, value, display_order)
SELECT ff.id, o.texto, o.texto, o.display_order
FROM dynamic_forms f
JOIN form_tabs t ON t.form_id = f.id AND t.deleted_at IS NULL
JOIN form_fields ff ON ff.tab_id = t.id AND ff.deleted_at IS NULL
CROSS JOIN (SELECT 1 AS display_order, 'Sí' AS texto UNION ALL SELECT 2, 'No') o
WHERE f.name = 'Hogar - Electricidad' AND f.status = 'Draft' AND f.deleted_at IS NULL
  AND NOT EXISTS (SELECT 1 FROM field_options x WHERE x.field_id = ff.id AND x.deleted_at IS NULL)
ORDER BY ff.id, o.display_order;

UPDATE dynamic_forms f
SET f.status = 'Published'
WHERE f.name = 'Hogar - Electricidad' AND f.status = 'Draft' AND f.deleted_at IS NULL
  AND 6 = (SELECT COUNT(*) FROM form_tabs t
           JOIN form_fields ff ON ff.tab_id = t.id AND ff.deleted_at IS NULL
           JOIN field_options o ON o.field_id = ff.id AND o.deleted_at IS NULL
           WHERE t.form_id = f.id AND t.deleted_at IS NULL);

INSERT INTO dynamic_form_services (form_id, service_id, target_location)
SELECT n.id, 455, 0
FROM (SELECT MAX(id) AS id FROM dynamic_forms
      WHERE name = 'Hogar - Electricidad' AND status = 'Published' AND deleted_at IS NULL) n
WHERE n.id IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM dynamic_form_services s WHERE s.service_id = 455 AND s.deleted_at IS NULL)
ON DUPLICATE KEY UPDATE form_id = VALUES(form_id), target_location = 0, deleted_at = NULL;

-- Debe devolver 3 filas, Published, con opciones "Sí | No".
SELECT f.id AS form_id, f.status, s.service_id, ff.k2_order, ff.code, ff.label,
       GROUP_CONCAT(o.value ORDER BY o.display_order SEPARATOR ' | ') AS opciones
FROM dynamic_form_services s
JOIN dynamic_forms f ON f.id = s.form_id
JOIN form_tabs t ON t.form_id = f.id AND t.deleted_at IS NULL
JOIN form_fields ff ON ff.tab_id = t.id AND ff.deleted_at IS NULL
LEFT JOIN field_options o ON o.field_id = ff.id AND o.deleted_at IS NULL
WHERE s.service_id = 455 AND s.deleted_at IS NULL
GROUP BY f.id, f.status, s.service_id, ff.id, ff.k2_order, ff.code, ff.label
ORDER BY ff.k2_order;

-- Rollback (quita la asignación y oculta el cuestionario):
-- UPDATE dynamic_form_services s JOIN dynamic_forms f ON f.id = s.form_id SET s.deleted_at = UTC_TIMESTAMP()
--   WHERE s.service_id = 455 AND f.name = 'Hogar - Electricidad';
-- UPDATE dynamic_forms SET deleted_at = UTC_TIMESTAMP() WHERE name = 'Hogar - Electricidad' AND deleted_at IS NULL;
