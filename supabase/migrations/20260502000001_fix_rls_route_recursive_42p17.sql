-- Quebra ciclos de RLS entre route_students <-> route_drivers (PostgreSQL 42P17).
-- Policies que fazem EXISTS numa tabela dentro da outra causam recursão infinita.
-- Helpers SECURITY DEFINER leem assignments sem reavaliar RLS sobre as mesmas policies.

CREATE OR REPLACE FUNCTION public.astug_student_on_route(p_route_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.route_students rs
    WHERE rs.route_id = p_route_id
      AND rs.user_id = auth.uid()
  );
$$;

CREATE OR REPLACE FUNCTION public.astug_driver_on_route(p_route_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.route_drivers rd
    WHERE rd.route_id = p_route_id
      AND rd.user_id = auth.uid()
  );
$$;

REVOKE ALL ON FUNCTION public.astug_student_on_route(uuid) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.astug_driver_on_route(uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.astug_student_on_route(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.astug_driver_on_route(uuid) TO authenticated;

DROP POLICY IF EXISTS "route_drivers_select_student" ON public.route_drivers;
CREATE POLICY "route_drivers_select_student"
  ON public.route_drivers FOR SELECT TO authenticated
  USING (public.astug_student_on_route(route_id));

DROP POLICY IF EXISTS "route_students_select_driver" ON public.route_students;
CREATE POLICY "route_students_select_driver"
  ON public.route_students FOR SELECT TO authenticated
  USING (public.astug_driver_on_route(route_id));
