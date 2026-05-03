-- Hotfix: garantir policy de INSERT em public.cities para gerente.
-- Sintoma no app gerente: PostgrestException 42501 "new row violates row-level security policy for table cities".
-- Causa típica: migrations/policies não aplicadas no projeto Supabase em produção.

-- 1) Garantir que o enum contém 'manager' (idempotente).
ALTER TYPE public.user_role ADD VALUE IF NOT EXISTS 'manager';

-- 2) Garantir que RLS está ligado em cities (idempotente).
ALTER TABLE public.cities ENABLE ROW LEVEL SECURITY;

-- 3) Criar a policy se estiver ausente.
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM pg_policies
    WHERE schemaname = 'public'
      AND tablename  = 'cities'
      AND policyname = 'cities_insert_manager'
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

