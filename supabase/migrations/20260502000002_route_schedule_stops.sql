-- Dados opcionais no cartão "rota de hoje": horário de saída, tipo de transporte, paragens.
-- Requer migração anterior com astug_*_on_route e is_astug_manager.

-- Cidade placeholder para novas rotas (nome único na tabela cities)
INSERT INTO public.cities (name)
SELECT 'Astug'
WHERE NOT EXISTS (SELECT 1 FROM public.cities c WHERE c.name = 'Astug');

-- Colunas opcionais em routes
ALTER TABLE public.routes ADD COLUMN IF NOT EXISTS departure_display text;
ALTER TABLE public.routes ADD COLUMN IF NOT EXISTS vehicle_kind text;
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint
    WHERE conname = 'routes_vehicle_kind_check'
  ) THEN
    ALTER TABLE public.routes ADD CONSTRAINT routes_vehicle_kind_check
      CHECK (vehicle_kind IS NULL OR vehicle_kind IN ('bus', 'van'));
  END IF;
END $$;

-- Tabela de paragens por rota
CREATE TABLE IF NOT EXISTS public.route_paradas (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  route_id uuid NOT NULL REFERENCES public.routes (id) ON DELETE CASCADE,
  sort_order int NOT NULL DEFAULT 0,
  nome text NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_route_paradas_route_sort
  ON public.route_paradas (route_id, sort_order);

ALTER TABLE public.route_paradas ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "route_paradas_select_manager" ON public.route_paradas;
CREATE POLICY "route_paradas_select_manager"
  ON public.route_paradas FOR SELECT TO authenticated
  USING (public.is_astug_manager());

DROP POLICY IF EXISTS "route_paradas_select_driver" ON public.route_paradas;
CREATE POLICY "route_paradas_select_driver"
  ON public.route_paradas FOR SELECT TO authenticated
  USING (public.astug_driver_on_route(route_id));

DROP POLICY IF EXISTS "route_paradas_select_student" ON public.route_paradas;
CREATE POLICY "route_paradas_select_student"
  ON public.route_paradas FOR SELECT TO authenticated
  USING (public.astug_student_on_route(route_id));

DROP POLICY IF EXISTS "route_paradas_insert_manager" ON public.route_paradas;
CREATE POLICY "route_paradas_insert_manager"
  ON public.route_paradas FOR INSERT TO authenticated
  WITH CHECK (public.is_astug_manager());

DROP POLICY IF EXISTS "route_paradas_update_manager" ON public.route_paradas;
CREATE POLICY "route_paradas_update_manager"
  ON public.route_paradas FOR UPDATE TO authenticated
  USING (public.is_astug_manager())
  WITH CHECK (public.is_astug_manager());

DROP POLICY IF EXISTS "route_paradas_delete_manager" ON public.route_paradas;
CREATE POLICY "route_paradas_delete_manager"
  ON public.route_paradas FOR DELETE TO authenticated
  USING (public.is_astug_manager());
