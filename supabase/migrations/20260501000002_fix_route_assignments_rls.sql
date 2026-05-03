-- Fix RLS de leitura em route_drivers e route_students
-- Problema: aluno_app e motorista_app não conseguem ler seus vínculos de rota,
-- o que quebra a comunicação entre apps. Causas comuns:
-- (1) policy genérica "route_drivers_read" / "route_students_read" foi removida
--     em produção sem ser substituída por policies específicas;
-- (2) policies existentes exigem checks redundantes em profiles que falham por RLS.
-- Solução: garantir RLS habilitado e criar/recriar policies SELECT específicas,
-- baseadas APENAS na atribuição (user_id em route_drivers/route_students).

-- 1) Garantir RLS habilitado
ALTER TABLE public.route_drivers ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.route_students ENABLE ROW LEVEL SECURITY;

-- 2) Limpar policies SELECT antigas/conflitantes (idempotente)
DROP POLICY IF EXISTS "route_drivers_read"             ON public.route_drivers;
DROP POLICY IF EXISTS "route_drivers_select_manager"   ON public.route_drivers;
DROP POLICY IF EXISTS "route_drivers_select_driver"    ON public.route_drivers;
DROP POLICY IF EXISTS "route_drivers_select_student"   ON public.route_drivers;

DROP POLICY IF EXISTS "route_students_read"            ON public.route_students;
DROP POLICY IF EXISTS "route_students_select_manager"  ON public.route_students;
DROP POLICY IF EXISTS "route_students_select_driver"   ON public.route_students;
DROP POLICY IF EXISTS "route_students_select_student"  ON public.route_students;

-- 3) Policies SELECT em route_drivers
--    a) Manager: vê tudo (usa is_astug_manager() criada em 20260429000001)
CREATE POLICY "route_drivers_select_manager"
  ON public.route_drivers FOR SELECT TO authenticated
  USING (public.is_astug_manager());

--    b) Driver: vê apenas suas próprias linhas (suas atribuições de ônibus)
CREATE POLICY "route_drivers_select_driver"
  ON public.route_drivers FOR SELECT TO authenticated
  USING (user_id = auth.uid());

--    c) Student: vê os motoristas das rotas em que ele está atribuído
--       (necessário para ver "quem é o motorista da minha rota")
CREATE POLICY "route_drivers_select_student"
  ON public.route_drivers FOR SELECT TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.route_students rs
      WHERE rs.user_id = auth.uid()
        AND rs.route_id = route_drivers.route_id
    )
  );

-- 4) Policies SELECT em route_students
--    a) Manager: vê tudo
CREATE POLICY "route_students_select_manager"
  ON public.route_students FOR SELECT TO authenticated
  USING (public.is_astug_manager());

--    b) Student: vê apenas suas próprias atribuições
CREATE POLICY "route_students_select_student"
  ON public.route_students FOR SELECT TO authenticated
  USING (user_id = auth.uid());

--    c) Driver: vê os alunos das rotas em que ele é motorista
--       (necessário para o motorista ver a lista de alunos da sua rota)
CREATE POLICY "route_students_select_driver"
  ON public.route_students FOR SELECT TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.route_drivers rd
      WHERE rd.user_id = auth.uid()
        AND rd.route_id = route_students.route_id
    )
  );
