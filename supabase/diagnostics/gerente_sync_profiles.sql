-- Diagnóstico: app gerente ↔ public.profiles (RLS)
-- Execute no SQL Editor do Studio ou em psql no container `db`.
-- Substitua e-mails e UUIDs pelos seus valores.

-- 1) Lista de pessoas só com "eu" no app?
--    Um manager deve ter role = 'manager' em public.profiles para a política
--    profiles_select_as_manager permitir SELECT em todas as linhas.
--    Substitua o UUID pelo id do utilizador com que faz login no gerente
--    (Authentication → Users, ou copie de public.profiles).

SELECT id, email, role, full_name
FROM public.profiles
WHERE id = 'gerente teste';

-- Se role não for 'manager', atualize (faça só para contas que devem ser gerentes):
--
-- UPDATE public.profiles SET role = 'manager' WHERE id = 'COLE_AQUI_O_UUID_DO_GERENTE';
--
-- Sem isto, o app só aplica a política RLS "só o meu perfil" e a lista de
-- pessoas parece "vazia" ou incompleta face ao que vê no Studio.

-- 2) Utilizador criado (Auth + perfil + papel)

SELECT
  u.id AS auth_user_id,
  u.email,
  u.created_at AS auth_created_at,
  p.id AS profile_id,
  p.role,
  p.full_name,
  p.city_id
FROM auth.users u
LEFT JOIN public.profiles p ON p.id = u.id
WHERE lower(u.email) = lower('gerente.teste@astug.demo');

-- 3) Motorista: vínculo a rotas

SELECT rd.*, r.name AS route_name
FROM public.route_drivers rd
JOIN public.routes r ON r.id = rd.route_id
WHERE rd.user_id = (
  SELECT id FROM auth.users WHERE lower(email) = lower('gerente.teste@astug.demo')
);
