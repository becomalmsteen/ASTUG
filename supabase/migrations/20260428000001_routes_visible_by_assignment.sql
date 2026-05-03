-- Acesso a rotas e vínculos aluno–rota baseado na atribuição do gerente,
-- não no papel em profiles. Evita motorista/aluno sem dados no app quando
-- perfil e atribuição divergem (ou dados legados).

DROP POLICY IF EXISTS "routes_select_driver" ON public.routes;
CREATE POLICY "routes_select_driver"
  ON public.routes FOR SELECT TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.route_drivers rd
      WHERE rd.user_id = auth.uid() AND rd.route_id = routes.id
    )
  );

DROP POLICY IF EXISTS "routes_select_student" ON public.routes;
CREATE POLICY "routes_select_student"
  ON public.routes FOR SELECT TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.route_students rs
      WHERE rs.user_id = auth.uid() AND rs.route_id = routes.id
    )
  );

DROP POLICY IF EXISTS "route_students_select_student" ON public.route_students;
CREATE POLICY "route_students_select_student"
  ON public.route_students FOR SELECT TO authenticated
  USING (user_id = auth.uid());
