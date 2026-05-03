-- Fix completo: garantir policies RLS para route_students
-- Problema: aluno não consegue ver suas próprias rotas atribuídas
-- Solução: criar policies específicas por papel (idempotente)

-- 1) Garantir RLS está ativo (idempotente)
ALTER TABLE public.route_students ENABLE ROW LEVEL SECURITY;

-- 2) Remover policy conflitante se existir
DROP POLICY IF EXISTS "route_students_read" ON public.route_students;

-- 3) Criar policies específicas por papel (idempotente)
DO $$
BEGIN
  -- Policy para gerentes (SELECT)
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public' AND tablename = 'route_students' AND policyname = 'route_students_select_manager'
  ) THEN
    EXECUTE $policy$
      CREATE POLICY "route_students_select_manager"
        ON public.route_students FOR SELECT TO authenticated
        USING (
          EXISTS (
            SELECT 1 FROM public.profiles p
            WHERE p.id = auth.uid() AND p.role = 'manager'
          )
        );
    $policy$;
  END IF;

  -- Policy para motoristas (SELECT - apenas alunos nas suas rotas)
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public' AND tablename = 'route_students' AND policyname = 'route_students_select_driver'
  ) THEN
    EXECUTE $policy$
      CREATE POLICY "route_students_select_driver"
        ON public.route_students FOR SELECT TO authenticated
        USING (
          EXISTS (
            SELECT 1 FROM public.profiles p
            WHERE p.id = auth.uid() AND p.role IN ('driver', 'both')
          )
          AND EXISTS (
            SELECT 1 FROM public.route_drivers rd
            WHERE rd.user_id = auth.uid() AND rd.route_id = route_students.route_id
          )
        );
    $policy$;
  END IF;

  -- Policy para estudantes (SELECT - apenas suas próprias atribuições)
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public' AND tablename = 'route_students' AND policyname = 'route_students_select_student'
  ) THEN
    EXECUTE $policy$
      CREATE POLICY "route_students_select_student"
        ON public.route_students FOR SELECT TO authenticated
        USING (
          EXISTS (
            SELECT 1 FROM public.profiles p
            WHERE p.id = auth.uid() AND p.role IN ('student', 'both')
          )
          AND user_id = auth.uid()
        );
    $policy$;
  END IF;
END
$$;

-- 4) Garantir policies de INSERT/DELETE para gerente (idempotente)
DO $$
BEGIN
  -- INSERT
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public' AND tablename = 'route_students' AND policyname = 'route_students_insert_manager'
  ) THEN
    EXECUTE $policy$
      CREATE POLICY "route_students_insert_manager"
        ON public.route_students FOR INSERT TO authenticated
        WITH CHECK (
          EXISTS (
            SELECT 1 FROM public.profiles p
            WHERE p.id = auth.uid() AND p.role = 'manager'
          )
        );
    $policy$;
  END IF;

  -- DELETE
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public' AND tablename = 'route_students' AND policyname = 'route_students_delete_manager'
  ) THEN
    EXECUTE $policy$
      CREATE POLICY "route_students_delete_manager"
        ON public.route_students FOR DELETE TO authenticated
        USING (
          EXISTS (
            SELECT 1 FROM public.profiles p
            WHERE p.id = auth.uid() AND p.role = 'manager'
          )
        );
    $policy$;
  END IF;
END
$$;
