-- 23505 (unique_violation) ao atribuir motorista: vários DELETE+INSERT no cliente
-- podem falhar por ordem ou corrida. Uma única transação no servidor garante
-- que o lugar do ônibus e o vínculo antigo do motorista são limpos antes do INSERT.

CREATE OR REPLACE FUNCTION public.assign_route_driver(
  p_route_id uuid,
  p_user_id uuid,
  p_bus_index int
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'not authenticated' USING ERRCODE = '28000';
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM public.profiles p
    WHERE p.id = auth.uid()
      AND p.role = 'manager'::public.user_role
  ) THEN
    RAISE EXCEPTION 'only route managers can assign drivers'
      USING ERRCODE = '42501';
  END IF;

  IF p_bus_index NOT IN (1, 2) THEN
    RAISE EXCEPTION 'invalid bus_index' USING ERRCODE = '22023';
  END IF;

  IF NOT EXISTS (SELECT 1 FROM public.routes r WHERE r.id = p_route_id) THEN
    RAISE EXCEPTION 'route not found' USING ERRCODE = 'P0002';
  END IF;

  IF NOT EXISTS (SELECT 1 FROM public.profiles u WHERE u.id = p_user_id) THEN
    RAISE EXCEPTION 'user profile not found' USING ERRCODE = 'P0002';
  END IF;

  DELETE FROM public.route_drivers
  WHERE user_id = p_user_id;

  DELETE FROM public.route_drivers
  WHERE route_id = p_route_id
    AND bus_index = p_bus_index;

  INSERT INTO public.route_drivers (route_id, user_id, bus_index)
  VALUES (p_route_id, p_user_id, p_bus_index);
END;
$$;

REVOKE ALL ON FUNCTION public.assign_route_driver(uuid, uuid, int) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.assign_route_driver(uuid, uuid, int) TO authenticated;
GRANT EXECUTE ON FUNCTION public.assign_route_driver(uuid, uuid, int) TO service_role;
