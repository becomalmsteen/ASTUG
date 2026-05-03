-- GPS (bus_positions) e sessões de presença: quem está em route_drivers para
-- essa rota (e ônibus, no caso de bus_positions) pode inserir, sem depender
-- do papel em profiles — alinha com contas criadas como student.

DROP POLICY IF EXISTS "bus_positions_insert" ON public.bus_positions;
CREATE POLICY "bus_positions_insert"
  ON public.bus_positions FOR INSERT TO authenticated
  WITH CHECK (
    driver_id = auth.uid()
    AND EXISTS (
      SELECT 1 FROM public.route_drivers rd
      WHERE rd.user_id = auth.uid()
        AND rd.route_id = bus_positions.route_id
        AND rd.bus_index = bus_positions.bus_index
    )
  );

DROP POLICY IF EXISTS "presence_sessions_insert" ON public.presence_sessions;
CREATE POLICY "presence_sessions_insert"
  ON public.presence_sessions FOR INSERT TO authenticated
  WITH CHECK (
    driver_id = auth.uid()
    AND EXISTS (
      SELECT 1 FROM public.route_drivers rd
      WHERE rd.user_id = auth.uid()
        AND rd.route_id = presence_sessions.route_id
    )
  );
