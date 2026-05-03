-- Fix completo: reorganizar policies RLS da tabela cities para gerente
-- Problema: conflito entre cities_read (public) e cities_insert_manager (gerente)
-- Solução: substituir cities_read por policies específicas por papel (idempotente)

-- 1) Remover policy conflitante se existir
DROP POLICY IF EXISTS "cities_read" ON public.cities;

-- 2) Criar policies específicas para SELECT (idempotente)
DO $$
BEGIN
  -- Policy para gerentes
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public' AND tablename = 'cities' AND policyname = 'cities_select_manager'
  ) THEN
    EXECUTE $policy$
      CREATE POLICY "cities_select_manager"
        ON public.cities FOR SELECT TO authenticated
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
    WHERE schemaname = 'public' AND tablename = 'cities' AND policyname = 'cities_select_driver'
  ) THEN
    EXECUTE $policy$
      CREATE POLICY "cities_select_driver"
        ON public.cities FOR SELECT TO authenticated
        USING (
          EXISTS (
            SELECT 1 FROM public.profiles p
            WHERE p.id = auth.uid() AND p.role IN ('driver', 'both')
          )
        );
    $policy$;
  END IF;

  -- Policy para estudantes
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public' AND tablename = 'cities' AND policyname = 'cities_select_student'
  ) THEN
    EXECUTE $policy$
      CREATE POLICY "cities_select_student"
        ON public.cities FOR SELECT TO authenticated
        USING (
          EXISTS (
            SELECT 1 FROM public.profiles p
            WHERE p.id = auth.uid() AND p.role IN ('student', 'both')
          )
        );
    $policy$;
  END IF;
END
$$;

-- 3) Garantir policy de INSERT para gerente (idempotente)
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public' AND tablename = 'cities' AND policyname = 'cities_insert_manager'
  ) THEN
    EXECUTE $policy$
      CREATE POLICY "cities_insert_manager"
        ON public.cities FOR INSERT TO authenticated
        WITH CHECK (
          EXISTS (
            SELECT 1 FROM public.profiles p
            WHERE p.id = auth.uid() AND p.role = 'manager'
          )
        );
    $policy$;
  END IF;
END
$$;
