-- Adiciona tabela itinerarios e vincula routes a ela
-- Itinerários representam os trajetos principais (ex: Distrito-Goiana, Goiana-Recife)

-- 1) Criar tabela
CREATE TABLE IF NOT EXISTS public.itinerarios (
  id    uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  nome  text NOT NULL UNIQUE,
  ordem int  NOT NULL DEFAULT 0
);

-- 2) Seed dos itinerários iniciais
INSERT INTO public.itinerarios (nome, ordem) VALUES
  ('Distrito-Goiana',    1),
  ('Goiana-Recife',      2),
  ('Goiana-João Pessoa', 3)
ON CONFLICT (nome) DO NOTHING;

-- 3) Adicionar coluna itinerario_id em routes (nullable para não quebrar dados existentes)
ALTER TABLE public.routes
  ADD COLUMN IF NOT EXISTS itinerario_id uuid
  REFERENCES public.itinerarios (id) ON DELETE SET NULL;

-- 4) RLS — habilitar na tabela
ALTER TABLE public.itinerarios ENABLE ROW LEVEL SECURITY;

-- 5) Políticas RLS (idempotentes)
DO $$
BEGIN
  -- SELECT: todos os autenticados podem ler itinerários
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public'
      AND tablename   = 'itinerarios'
      AND policyname  = 'itinerarios_select_authenticated'
  ) THEN
    EXECUTE $policy$
      CREATE POLICY "itinerarios_select_authenticated"
        ON public.itinerarios FOR SELECT TO authenticated
        USING (true);
    $policy$;
  END IF;

  -- INSERT: apenas manager
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public'
      AND tablename   = 'itinerarios'
      AND policyname  = 'itinerarios_insert_manager'
  ) THEN
    EXECUTE $policy$
      CREATE POLICY "itinerarios_insert_manager"
        ON public.itinerarios FOR INSERT TO authenticated
        WITH CHECK (
          EXISTS (
            SELECT 1 FROM public.profiles p
            WHERE p.id = auth.uid() AND p.role = 'manager'
          )
        );
    $policy$;
  END IF;

  -- UPDATE: apenas manager
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public'
      AND tablename   = 'itinerarios'
      AND policyname  = 'itinerarios_update_manager'
  ) THEN
    EXECUTE $policy$
      CREATE POLICY "itinerarios_update_manager"
        ON public.itinerarios FOR UPDATE TO authenticated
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

  -- DELETE: apenas manager
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public'
      AND tablename   = 'itinerarios'
      AND policyname  = 'itinerarios_delete_manager'
  ) THEN
    EXECUTE $policy$
      CREATE POLICY "itinerarios_delete_manager"
        ON public.itinerarios FOR DELETE TO authenticated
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
