-- 42501 ao atribuir motorista: políticas em route_drivers que fazem
-- EXISTS (SELECT ... profiles ...) podem falhar conforme ordem/RLS.
-- Função STABLE SECURITY DEFINER lê profiles com privilégios do dono,
-- sem abrir dados alheios — só devolve se auth.uid() é gerente.

CREATE OR REPLACE FUNCTION public.is_astug_manager()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.profiles p
    WHERE p.id = auth.uid()
      AND p.role = 'manager'::public.user_role
  );
$$;

REVOKE ALL ON FUNCTION public.is_astug_manager() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.is_astug_manager() TO authenticated;
GRANT EXECUTE ON FUNCTION public.is_astug_manager() TO service_role;

DROP POLICY IF EXISTS "route_drivers_insert_manager" ON public.route_drivers;
CREATE POLICY "route_drivers_insert_manager"
  ON public.route_drivers FOR INSERT TO authenticated
  WITH CHECK (public.is_astug_manager());

DROP POLICY IF EXISTS "route_drivers_update_manager" ON public.route_drivers;
CREATE POLICY "route_drivers_update_manager"
  ON public.route_drivers FOR UPDATE TO authenticated
  USING (public.is_astug_manager())
  WITH CHECK (public.is_astug_manager());

DROP POLICY IF EXISTS "route_drivers_delete_manager" ON public.route_drivers;
CREATE POLICY "route_drivers_delete_manager"
  ON public.route_drivers FOR DELETE TO authenticated
  USING (public.is_astug_manager());
