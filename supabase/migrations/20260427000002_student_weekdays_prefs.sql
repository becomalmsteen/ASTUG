-- Preferências do aluno: quantos dias por semana usa o ônibus + quais dias.
-- Guardado no próprio profile para estatísticas futuras.

ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS bus_days_per_week int,
  ADD COLUMN IF NOT EXISTS bus_weekdays smallint[]; -- 1=Seg ... 7=Dom

-- Valores válidos (opcional, só para ajudar a manter limpo).
-- Não colocamos CHECK rígido para não quebrar dados antigos.

