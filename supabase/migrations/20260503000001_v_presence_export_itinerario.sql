-- Inclui itinerário nas linhas de export de presenças para filtros por itinerário no app gerente.
--
-- Nota: PostgreSQL recusa CREATE OR REPLACE VIEW quando a lista de colunas
-- muda de forma incompatível com a vista antiga (42P16). Dropar e recriar resolve.

DROP VIEW IF EXISTS public.v_presence_export_detail;

CREATE VIEW public.v_presence_export_detail AS
SELECT
  date_trunc('month', ps.started_at)::date AS reference_month,
  ps.id AS session_id,
  ps.started_at AS session_started_at,
  r.id AS route_id,
  r.name AS route_name,
  r.itinerario_id,
  i.nome AS itinerario_nome,
  c.name AS city_name,
  pa.student_id,
  p.email AS student_email,
  p.full_name AS student_name,
  p.school_name,
  p.phone,
  p.address_text,
  pa.answer,
  pa.answered_at
FROM public.presence_answers pa
JOIN public.presence_sessions ps ON ps.id = pa.session_id
JOIN public.routes r ON r.id = ps.route_id
JOIN public.cities c ON c.id = r.city_id
LEFT JOIN public.itinerarios i ON i.id = r.itinerario_id
JOIN public.profiles p ON p.id = pa.student_id;

COMMENT ON VIEW public.v_presence_export_detail IS
  'Linhas por resposta de presença; inclui itinerario_id/itinerario_nome para relatórios.';

GRANT SELECT ON public.v_presence_export_detail TO authenticated;
