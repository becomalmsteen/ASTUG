-- Coordenadas da escola por rota (ETA aluno → escola) + endurecimento comum ao Advisor.

ALTER TABLE public.routes
  ADD COLUMN IF NOT EXISTS school_lat double precision,
  ADD COLUMN IF NOT EXISTS school_lng double precision;

COMMENT ON COLUMN public.routes.school_lat IS 'Latitude do ponto da escola (destino comum da rota).';
COMMENT ON COLUMN public.routes.school_lng IS 'Longitude do ponto da escola.';

-- Índices em FKs (avisos de performance do Advisor).
CREATE INDEX IF NOT EXISTS idx_route_drivers_route_id ON public.route_drivers (route_id);
CREATE INDEX IF NOT EXISTS idx_route_drivers_user_id ON public.route_drivers (user_id);
CREATE INDEX IF NOT EXISTS idx_route_students_route_id ON public.route_students (route_id);
CREATE INDEX IF NOT EXISTS idx_route_students_user_id ON public.route_students (user_id);
CREATE INDEX IF NOT EXISTS idx_bus_positions_route_id ON public.bus_positions (route_id);
CREATE INDEX IF NOT EXISTS idx_chat_messages_route_id ON public.chat_messages (route_id);
CREATE INDEX IF NOT EXISTS idx_app_notifications_user_id ON public.app_notifications (user_id);
CREATE INDEX IF NOT EXISTS idx_presence_sessions_route_id ON public.presence_sessions (route_id);
CREATE INDEX IF NOT EXISTS idx_presence_answers_session_id ON public.presence_answers (session_id);

-- search_path fixo em função sem SECURITY DEFINER (evita mutable search_path).
CREATE OR REPLACE FUNCTION public.touch_profiles_updated_at()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = public
AS $$
BEGIN
  NEW.updated_at := now();
  RETURN NEW;
END;
$$;

-- Vista de relatório: avaliar com privilégios do utilizador que consulta (RLS nas tabelas base).
ALTER VIEW public.v_presence_export_detail SET (security_invoker = true);
