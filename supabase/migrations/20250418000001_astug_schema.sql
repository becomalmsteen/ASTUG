-- ASTUG: transporte escolar — schema inicial + RLS
-- Rota demo fixa para vínculos do usuário de teste cursofnde@gmail.com

CREATE EXTENSION IF NOT EXISTS "pgcrypto";

DO $$ BEGIN
  CREATE TYPE public.user_role AS ENUM ('driver', 'student', 'both');
EXCEPTION
  WHEN duplicate_object THEN NULL;
END $$;

CREATE TABLE public.profiles (
  id uuid PRIMARY KEY REFERENCES auth.users (id) ON DELETE CASCADE,
  email text UNIQUE NOT NULL,
  full_name text,
  role public.user_role NOT NULL DEFAULT 'student',
  phone text,
  school_name text,
  address_text text,
  address_lat double precision,
  address_lng double precision,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX idx_profiles_email ON public.profiles (email);

CREATE TABLE public.cities (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  name text NOT NULL UNIQUE
);

CREATE TABLE public.routes (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  city_id uuid NOT NULL REFERENCES public.cities (id) ON DELETE CASCADE,
  name text NOT NULL,
  capacity int NOT NULL DEFAULT 45,
  UNIQUE (city_id, name)
);

CREATE TABLE public.route_drivers (
  route_id uuid NOT NULL REFERENCES public.routes (id) ON DELETE CASCADE,
  user_id uuid NOT NULL REFERENCES public.profiles (id) ON DELETE CASCADE,
  bus_index int NOT NULL CHECK (bus_index IN (1, 2)),
  PRIMARY KEY (route_id, user_id),
  UNIQUE (route_id, bus_index)
);

CREATE TABLE public.route_students (
  route_id uuid NOT NULL REFERENCES public.routes (id) ON DELETE CASCADE,
  user_id uuid NOT NULL REFERENCES public.profiles (id) ON DELETE CASCADE,
  PRIMARY KEY (route_id, user_id)
);

CREATE TABLE public.bus_positions (
  route_id uuid NOT NULL REFERENCES public.routes (id) ON DELETE CASCADE,
  bus_index int NOT NULL CHECK (bus_index IN (1, 2)),
  driver_id uuid NOT NULL REFERENCES public.profiles (id) ON DELETE CASCADE,
  lat double precision NOT NULL,
  lng double precision NOT NULL,
  updated_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (route_id, bus_index)
);

CREATE TABLE public.presence_sessions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  route_id uuid NOT NULL REFERENCES public.routes (id) ON DELETE CASCADE,
  driver_id uuid NOT NULL REFERENCES public.profiles (id) ON DELETE CASCADE,
  started_at timestamptz NOT NULL DEFAULT now(),
  closed_at timestamptz
);

CREATE TABLE public.presence_answers (
  session_id uuid NOT NULL REFERENCES public.presence_sessions (id) ON DELETE CASCADE,
  student_id uuid NOT NULL REFERENCES public.profiles (id) ON DELETE CASCADE,
  answer boolean NOT NULL,
  answered_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (session_id, student_id)
);

CREATE TABLE public.chat_messages (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  route_id uuid NOT NULL REFERENCES public.routes (id) ON DELETE CASCADE,
  from_user_id uuid NOT NULL REFERENCES public.profiles (id) ON DELETE CASCADE,
  channel text NOT NULL CHECK (channel IN ('student_driver', 'driver_crew')),
  body text NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE public.app_notifications (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES public.profiles (id) ON DELETE CASCADE,
  title text NOT NULL,
  body text NOT NULL,
  read_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now()
);

INSERT INTO public.cities (id, name)
VALUES ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'Cidade Demo')
ON CONFLICT (id) DO NOTHING;

INSERT INTO public.routes (id, city_id, name, capacity)
VALUES (
  'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb',
  'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
  'Rota Demo',
  45
)
ON CONFLICT (id) DO NOTHING;

CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  demo_route uuid := 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb';
  r public.user_role;
BEGIN
  IF new.email IS NOT NULL AND lower(new.email) = 'cursofnde@gmail.com' THEN
    r := 'both';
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

  IF new.email IS NOT NULL AND lower(new.email) = 'cursofnde@gmail.com' THEN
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

DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();

CREATE OR REPLACE FUNCTION public.touch_profiles_updated_at()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
  NEW.updated_at := now();
  RETURN NEW;
END;
$$;

CREATE TRIGGER profiles_updated_at
  BEFORE UPDATE ON public.profiles
  FOR EACH ROW EXECUTE FUNCTION public.touch_profiles_updated_at();

CREATE OR REPLACE FUNCTION public.after_presence_answer()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  cap int;
  yes_count int;
  excess int;
  r_route uuid;
BEGIN
  SELECT r.capacity, ps.route_id INTO cap, r_route
  FROM public.presence_sessions ps
  JOIN public.routes r ON r.id = ps.route_id
  WHERE ps.id = NEW.session_id;

  SELECT count(*) INTO yes_count
  FROM public.presence_answers
  WHERE session_id = NEW.session_id AND answer = true;

  IF yes_count > cap THEN
    excess := yes_count - cap;
    INSERT INTO public.app_notifications (user_id, title, body)
    SELECT d.user_id,
           'Lotação excedida',
           'Há ' || excess::text || ' aluno(s) para ônibus de suporte.'
    FROM public.route_drivers d
    WHERE d.route_id = r_route AND d.bus_index = 1
    LIMIT 1;

    INSERT INTO public.app_notifications (user_id, title, body)
    SELECT pa.student_id,
           'Ônibus de suporte',
           'Por ordem de resposta, utilize o ônibus de suporte nesta viagem.'
    FROM (
      SELECT student_id, answered_at
      FROM public.presence_answers
      WHERE session_id = NEW.session_id AND answer = true
      ORDER BY answered_at DESC
      LIMIT excess
    ) pa;
  END IF;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS tr_presence_overflow ON public.presence_answers;
CREATE TRIGGER tr_presence_overflow
  AFTER INSERT OR UPDATE ON public.presence_answers
  FOR EACH ROW
  WHEN (NEW.answer = true)
  EXECUTE FUNCTION public.after_presence_answer();

ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.cities ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.routes ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.route_drivers ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.route_students ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.bus_positions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.presence_sessions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.presence_answers ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.chat_messages ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.app_notifications ENABLE ROW LEVEL SECURITY;

CREATE POLICY "profiles_select_own"
  ON public.profiles FOR SELECT TO authenticated
  USING (id = auth.uid());

CREATE POLICY "profiles_update_own"
  ON public.profiles FOR UPDATE TO authenticated
  USING (id = auth.uid());

CREATE POLICY "cities_read"
  ON public.cities FOR SELECT TO authenticated USING (true);

CREATE POLICY "routes_read"
  ON public.routes FOR SELECT TO authenticated USING (true);

CREATE POLICY "route_drivers_read"
  ON public.route_drivers FOR SELECT TO authenticated USING (true);

CREATE POLICY "route_students_read"
  ON public.route_students FOR SELECT TO authenticated USING (true);

CREATE POLICY "bus_positions_read"
  ON public.bus_positions FOR SELECT TO authenticated USING (true);

CREATE POLICY "bus_positions_insert"
  ON public.bus_positions FOR INSERT TO authenticated
  WITH CHECK (
    driver_id = auth.uid()
    AND EXISTS (
      SELECT 1 FROM public.profiles p
      WHERE p.id = auth.uid() AND p.role IN ('driver', 'both')
    )
  );

CREATE POLICY "bus_positions_update"
  ON public.bus_positions FOR UPDATE TO authenticated
  USING (driver_id = auth.uid())
  WITH CHECK (driver_id = auth.uid());

CREATE POLICY "bus_positions_delete"
  ON public.bus_positions FOR DELETE TO authenticated
  USING (driver_id = auth.uid());

CREATE POLICY "presence_sessions_select"
  ON public.presence_sessions FOR SELECT TO authenticated USING (true);

CREATE POLICY "presence_sessions_insert"
  ON public.presence_sessions FOR INSERT TO authenticated
  WITH CHECK (
    driver_id = auth.uid()
    AND EXISTS (
      SELECT 1 FROM public.profiles p
      WHERE p.id = auth.uid() AND p.role IN ('driver', 'both')
    )
  );

CREATE POLICY "presence_answers_select"
  ON public.presence_answers FOR SELECT TO authenticated USING (true);

CREATE POLICY "presence_answers_insert"
  ON public.presence_answers FOR INSERT TO authenticated
  WITH CHECK (student_id = auth.uid());

CREATE POLICY "presence_answers_update"
  ON public.presence_answers FOR UPDATE TO authenticated
  USING (student_id = auth.uid());

CREATE POLICY "chat_select_route"
  ON public.chat_messages FOR SELECT TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.route_students rs
      WHERE rs.route_id = chat_messages.route_id AND rs.user_id = auth.uid()
    )
    OR EXISTS (
      SELECT 1 FROM public.route_drivers rd
      WHERE rd.route_id = chat_messages.route_id AND rd.user_id = auth.uid()
    )
  );

CREATE POLICY "chat_insert"
  ON public.chat_messages FOR INSERT TO authenticated
  WITH CHECK (
    from_user_id = auth.uid()
    AND (
      EXISTS (
        SELECT 1 FROM public.route_students rs
        WHERE rs.route_id = chat_messages.route_id AND rs.user_id = auth.uid()
      )
      OR EXISTS (
        SELECT 1 FROM public.route_drivers rd
        WHERE rd.route_id = chat_messages.route_id AND rd.user_id = auth.uid()
      )
    )
  );

CREATE POLICY "notif_select_own"
  ON public.app_notifications FOR SELECT TO authenticated
  USING (user_id = auth.uid());

CREATE POLICY "notif_update_own"
  ON public.app_notifications FOR UPDATE TO authenticated
  USING (user_id = auth.uid());

ALTER PUBLICATION supabase_realtime ADD TABLE public.bus_positions;
ALTER PUBLICATION supabase_realtime ADD TABLE public.presence_sessions;
ALTER PUBLICATION supabase_realtime ADD TABLE public.presence_answers;
ALTER PUBLICATION supabase_realtime ADD TABLE public.chat_messages;
ALTER PUBLICATION supabase_realtime ADD TABLE public.app_notifications;
