-- Fix completo: reorganizar policies RLS da tabela routes para gerente
-- Problema: conflito entre routes_read (public) e routes_*_manager (gerente)
-- Solução: substituir routes_read por policies específicas por papel (idempotente)

-- 1) Remover policy conflitante se existir
DROP POLICY IF EXISTS "routes_read" ON public.routes;

-- 2) Criar policies específicas para SELECT (idempotente)
DO $$
BEGIN
  -- Policy para gerentes
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public' AND tablename = 'routes' AND policyname = 'routes_select_manager'
  ) THEN
    EXECUTE $policy$
      CREATE POLICY "routes_select_manager"
        ON public.routes FOR SELECT TO authenticated
        USING (
          EXISTS (
            SELECT 1 FROM public.profiles p
            WHERE p.id = auth.uid() AND p.role = 'manager'
          )
        );
    $policy$;
  END IF;

  -- Policy para motoristas
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public' AND tablename = 'routes' AND policyname = 'routes_select_driver'
  ) THEN
    EXECUTE $policy$
      CREATE POLICY "routes_select_driver"
        ON public.routes FOR SELECT TO authenticated
        USING (
          EXISTS (
            SELECT 1 FROM public.profiles p
            WHERE p.id = auth.uid() AND p.role IN ('driver', 'both')
          )
          AND EXISTS (
            SELECT 1 FROM public.route_drivers rd
            WHERE rd.user_id = auth.uid() AND rd.route_id = routes.id
          )
        );
    $policy$;
  END IF;

  -- Policy para estudantes
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public' AND tablename = 'routes' AND policyname = 'routes_select_student'
  ) THEN
    EXECUTE $policy$
      CREATE POLICY "routes_select_student"
        ON public.routes FOR SELECT TO authenticated
        USING (
          EXISTS (
            SELECT 1 FROM public.profiles p
            WHERE p.id = auth.uid() AND p.role IN ('student', 'both')
          )
          AND EXISTS (
            SELECT 1 FROM public.route_students rs
            WHERE rs.user_id = auth.uid() AND rs.route_id = routes.id
          )
        );
    $policy$;
  END IF;
END
$$;

-- 3) Garantir policies de INSERT/UPDATE/DELETE para gerente (idempotente)
DO $$
BEGIN
  -- INSERT
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public' AND tablename = 'routes' AND policyname = 'routes_insert_manager'
  ) THEN
    EXECUTE $policy$
      CREATE POLICY "routes_insert_manager"
        ON public.routes FOR INSERT TO authenticated
        WITH CHECK (
          EXISTS (
            SELECT 1 FROM public.profiles p
            WHERE p.id = auth.uid() AND p.role = 'manager'
          )
        );
    $policy$;
  END IF;

  -- UPDATE
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public' AND tablename = 'routes' AND policyname = 'routes_update_manager'
  ) THEN
    EXECUTE $policy$
      CREATE POLICY "routes_update_manager"
        ON public.routes FOR UPDATE TO authenticated
        USING (
          EXISTS (
            SELECT 1 FROM public.profiles p
            WHERE p.id = auth.uid() AND p.role = 'manager'
          )
        )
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
    WHERE schemaname = 'public' AND tablename = 'routes' AND policyname = 'routes_delete_manager'
  ) THEN
    EXECUTE $policy$
      CREATE POLICY "routes_delete_manager"
        ON public.routes FOR DELETE TO authenticated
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
