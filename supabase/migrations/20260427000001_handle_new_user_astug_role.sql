-- Papel inicial no perfil: o trigger handle_new_user passava sempre a 'student'
-- (exceto convite de gerente / e-mail demo). A Edge Function admin-create-user
-- envia astug_role em user_metadata (apenas student | driver | both).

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
  meta_role text;
BEGIN
  e := lower(coalesce(new.email, ''));

  IF e = 'cursofnde@gmail.com' THEN
    r := 'both';
  ELSIF EXISTS (
    SELECT 1 FROM public.manager_invites mi WHERE lower(mi.email) = e
  ) THEN
    r := 'manager';
  ELSE
    meta_role := lower(trim(coalesce(new.raw_user_meta_data->>'astug_role', '')));
    IF meta_role IN ('student', 'driver', 'both') THEN
      r := meta_role::public.user_role;
    ELSE
      r := 'student';
    END IF;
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
