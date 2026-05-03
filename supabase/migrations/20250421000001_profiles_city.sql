-- Coluna opcional `city_id` em profiles para ligar um aluno à cidade de residência.
-- Usada pelo app gerente para sugerir rotas da mesma cidade.

ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS city_id uuid REFERENCES public.cities (id);

CREATE INDEX IF NOT EXISTS idx_profiles_city ON public.profiles (city_id);
