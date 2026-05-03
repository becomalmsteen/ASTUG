-- Convite de gerentes: permite "pré-cadastrar" e-mails que ganharão role=manager
-- automaticamente no primeiro login (criação do usuário em auth.users).
--
-- Fluxo:
-- 1) Um gerente (ou admin no Studio) insere o e-mail em public.manager_invites
-- 2) Quando o usuário criar conta com esse e-mail, o trigger handle_new_user
--    cria o profile já com role=manager e consome (deleta) o convite.

CREATE TABLE IF NOT EXISTS public.manager_invites (
  email text PRIMARY KEY,
  created_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE public.manager_invites ENABLE ROW LEVEL SECURITY;

-- Apenas gerentes podem gerir a lista de convites.
CREATE POLICY "manager_invites_select_manager"
  ON public.manager_invites FOR SELECT TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.profiles p
      WHERE p.id = auth.uid() AND p.role = 'manager'
    )
  );

CREATE POLICY "manager_invites_insert_manager"
  ON public.manager_invites FOR INSERT TO authenticated
  WITH CHECK (
    EXISTS (
      SELECT 1 FROM public.profiles p
      WHERE p.id = auth.uid() AND p.role = 'manager'
    )
  );

CREATE POLICY "manager_invites_delete_manager"
  ON public.manager_invites FOR DELETE TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.profiles p
      WHERE p.id = auth.uid() AND p.role = 'manager'
    )
  );

-- Atualiza o trigger para aplicar role=manager quando houver convite.
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  demo_route uuid := 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb';
  r public.user_role;
  e text;
BEGIN
  e := lower(coalesce(new.email, ''));

  IF e = 'cursofnde@gmail.com' THEN
    r := 'both';
  ELSIF EXISTS (
    SELECT 1 FROM public.manager_invites mi WHERE lower(mi.email) = e
  ) THEN
    r := 'manager';
  ELSE
    r := 'student';
  END IF;

  INSERT INTO public.profiles (id, email, full_name, role)
  VALUES (
    new.id,
    coalesce(new.email, ''),
    coalesce(
      new.raw_user_meta_data->>'full_name',
      new.raw_user_meta_data->>'name',
      'Usuário'
    ),
    r
  );

  -- Consome o convite (se houver) para evitar reutilização.
  IF r = 'manager' THEN
    DELETE FROM public.manager_invites WHERE lower(email) = e;
  END IF;

  IF e = 'cursofnde@gmail.com' THEN
    INSERT INTO public.route_drivers (route_id, user_id, bus_index)
    VALUES (demo_route, new.id, 1)
    ON CONFLICT DO NOTHING;

    INSERT INTO public.route_students (route_id, user_id)
    VALUES (demo_route, new.id)
    ON CONFLICT DO NOTHING;
  END IF;

  RETURN new;
END;
$$;

