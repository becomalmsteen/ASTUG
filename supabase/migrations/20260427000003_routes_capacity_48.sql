-- Ajuste padrão de capacidade de rota para 48 lugares.
-- (O app motorista usa routes.capacity quando existir; fallback 48.)

ALTER TABLE public.routes
  ALTER COLUMN capacity SET DEFAULT 48;

