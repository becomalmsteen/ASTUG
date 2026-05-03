-- =============================================================================
-- RESET COMPLETO DO BANCO — apaga tudo do schema public
-- Cole no SQL Editor do Supabase Studio e clique em Run.
-- Depois rode as migrations do zero.
-- =============================================================================

-- 1) Remover triggers manualmente (antes de apagar tabelas)
DROP TRIGGER IF EXISTS on_auth_user_created       ON auth.users;
DROP TRIGGER IF EXISTS profiles_updated_at        ON public.profiles;
DROP TRIGGER IF EXISTS tr_presence_overflow       ON public.presence_answers;

-- 2) Remover funções
DROP FUNCTION IF EXISTS public.handle_new_user()             CASCADE;
DROP FUNCTION IF EXISTS public.touch_profiles_updated_at()   CASCADE;
DROP FUNCTION IF EXISTS public.after_presence_answer()       CASCADE;
DROP FUNCTION IF EXISTS public.get_my_role()                 CASCADE;

-- 3) Remover tabelas (ordem importa por causa das FK)
DROP TABLE IF EXISTS public.presence_answers     CASCADE;
DROP TABLE IF EXISTS public.presence_sessions    CASCADE;
DROP TABLE IF EXISTS public.chat_messages        CASCADE;
DROP TABLE IF EXISTS public.app_notifications    CASCADE;
DROP TABLE IF EXISTS public.bus_positions        CASCADE;
DROP TABLE IF EXISTS public.route_students       CASCADE;
DROP TABLE IF EXISTS public.route_drivers        CASCADE;
DROP TABLE IF EXISTS public.routes               CASCADE;
DROP TABLE IF EXISTS public.cities               CASCADE;
DROP TABLE IF EXISTS public.manager_invites      CASCADE;
DROP TABLE IF EXISTS public.profiles             CASCADE;

-- 4) Remover tipos/enums
DROP TYPE IF EXISTS public.user_role CASCADE;

-- 5) Tabela de controlo de migrations do Supabase CLI (opcional — apaga histórico)
-- ATENÇÃO: só descomentar se quiser replicar as migrations do zero via CLI
-- DELETE FROM supabase_migrations.schema_migrations;

SELECT 'Reset concluído. Agora rode as migrations.' AS status;
