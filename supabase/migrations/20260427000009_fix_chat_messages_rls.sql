-- Fix completo: garantir policies RLS para chat_messages
-- Problema: aluno e motorista não conseguem acessar chat
-- Solução: criar policies específicas por papel (idempotente)

-- 1) Garantir RLS está ativo (idempotente)
ALTER TABLE public.chat_messages ENABLE ROW LEVEL SECURITY;

-- 2) Remover policy conflitante se existir
DROP POLICY IF EXISTS "chat_read" ON public.chat_messages;

-- 3) Criar policies específicas por papel (idempotente)
DO $$
BEGIN
  -- Policy para gerentes (ALL - já existe, mas garantindo)
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public' AND tablename = 'chat_messages' AND policyname = 'chat_all_manager'
  ) THEN
    EXECUTE $policy$
      CREATE POLICY "chat_all_manager"
        ON public.chat_messages FOR ALL TO authenticated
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

  -- Policy para motoristas (SELECT/INSERT - apenas chat das suas rotas)
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public' AND tablename = 'chat_messages' AND policyname = 'chat_all_driver'
  ) THEN
    EXECUTE $policy$
      CREATE POLICY "chat_all_driver"
        ON public.chat_messages FOR ALL TO authenticated
        USING (
          EXISTS (
            SELECT 1 FROM public.profiles p
            WHERE p.id = auth.uid() AND p.role IN ('driver', 'both')
          )
          AND EXISTS (
            SELECT 1 FROM public.route_drivers rd
            WHERE rd.user_id = auth.uid() AND rd.route_id = chat_messages.route_id
          )
        )
        WITH CHECK (
          EXISTS (
            SELECT 1 FROM public.profiles p
            WHERE p.id = auth.uid() AND p.role IN ('driver', 'both')
          )
          AND EXISTS (
            SELECT 1 FROM public.route_drivers rd
            WHERE rd.user_id = auth.uid() AND rd.route_id = chat_messages.route_id
          )
        );
    $policy$;
  END IF;

  -- Policy para estudantes (SELECT/INSERT - apenas chat das suas rotas)
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public' AND tablename = 'chat_messages' AND policyname = 'chat_all_student'
  ) THEN
    EXECUTE $policy$
      CREATE POLICY "chat_all_student"
        ON public.chat_messages FOR ALL TO authenticated
        USING (
          EXISTS (
            SELECT 1 FROM public.profiles p
            WHERE p.id = auth.uid() AND p.role IN ('student', 'both')
          )
          AND EXISTS (
            SELECT 1 FROM public.route_students rs
            WHERE rs.user_id = auth.uid() AND rs.route_id = chat_messages.route_id
          )
        )
        WITH CHECK (
          EXISTS (
            SELECT 1 FROM public.profiles p
            WHERE p.id = auth.uid() AND p.role IN ('student', 'both')
          )
          AND EXISTS (
            SELECT 1 FROM public.route_students rs
            WHERE rs.user_id = auth.uid() AND rs.route_id = chat_messages.route_id
          )
        );
    $policy$;
  END IF;
END
$$;
