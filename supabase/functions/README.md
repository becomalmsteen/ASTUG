# Supabase Edge Functions (ASTUG)

Este repositório inclui funções para tarefas administrativas que **não podem** ser feitas com a AnonKey no app (por segurança), como **criar utilizadores no Auth**.

## Função `admin-create-user`

- **Objetivo**: permitir que o app `gerente_app` crie utilizadores (aluno/motorista) no Supabase Auth sem você precisar abrir o Studio.
- **Segurança**: a função só permite execução para quem tem `role = 'manager'` em `public.profiles`.
- **Papel do novo utilizador**: o body pode incluir `role` (`student` \| `driver` \| `both`); isso vai em `user_metadata.astug_role` e o trigger `handle_new_user` usa ao inserir em `public.profiles` (migração `20260427000001_handle_new_user_astug_role.sql`).
- **Perfil garantido**: após `auth.admin.createUser`, a função faz `upsert` em `public.profiles` com a `service_role`, para o app não depender só do trigger (útil em self-hosted).
- **Chave necessária**: `SUPABASE_SERVICE_ROLE_KEY` (fica **somente** no ambiente do Supabase Functions).

### Deploy (via Supabase CLI)

1) Instale a CLI e faça login.
2) No projeto Supabase, configure os secrets:

```bash
supabase secrets set SUPABASE_URL="https://SEU-PROJETO.supabase.co"
supabase secrets set SUPABASE_SERVICE_ROLE_KEY="SUA_SERVICE_ROLE_KEY"
```

3) Deploy:

```bash
supabase functions deploy admin-create-user
```

Depois disso, no `gerente_app`, ao criar uma pessoa nova, informe uma senha e clique **Guardar**: o app tentará chamar a função e criar o login automaticamente.

## Função `admin-assign-student-route`

- **Objetivo**: atribuir rota a um aluno (cria linha em `public.route_students`) de forma confiável no self-hosted.
- **Uso**: o `gerente_app` chama esta função ao guardar um aluno com rota selecionada.

## Função `admin-assign-driver-route`

- **Objetivo**: atribuir rota/ônibus a um motorista (cria linha em `public.route_drivers`) substituindo o motorista do mesmo ônibus/rota quando necessário.
- **Uso**: o `gerente_app` chama esta função ao guardar um motorista com rota selecionada.

## Função `driver-start-presence-session`

- **Objetivo**: quando o motorista tocar em **Qt Alunos**, criar `presence_sessions` e inserir avisos em `public.app_notifications` para todos os alunos da rota.
- **Uso**: o `motorista_app` chama esta função; os alunos recebem:
  - um aviso na aba **Avisos** (lido de `app_notifications`)
  - e o popup em tempo real (Reatime) via `PresencePromptListener` (escuta `presence_sessions`).

### Deploy (self-hosted no iContainer / volume `functions/main`)

Pelo que a sua foto mostra, o Supabase está montando as Edge Functions a partir deste caminho no host:

- `/etc/icontainer/apps/supabase/supabase/volumes/functions`
- e já existe a pasta `main` (é nela que as funções “ativas” devem ficar)

Então, para publicar a função `admin-create-user` nesse ambiente:

1) **Crie (ou copie) a pasta da função dentro de `main`**:

- **Destino**: `/etc/icontainer/apps/supabase/supabase/volumes/functions/main/admin-create-user/index.ts`
- **Origem no repositório**: `supabase/functions/admin-create-user/index.ts`

2) **Garanta as variáveis de ambiente no serviço de Functions** (no seu stack/compose do Supabase):

- `SUPABASE_URL`
- `SUPABASE_SERVICE_ROLE_KEY`

3) **Reinicie o serviço de functions** (ou o stack do Supabase) para ele recarregar o código e os secrets.

4) **Teste chamando a função** pelo app (fluxo normal) ou via HTTP (POST) com o header `Authorization: Bearer <jwt-do-manager>`.

#### Onde colocar a pasta `admin-create-user` (importante)

No `docker-compose` oficial do stack self-hosted, o serviço `functions` costuma usar:

- `command: start --main-service /home/deno/functions/main`
- volume: `./volumes/functions` → `/home/deno/functions`

Isso significa que o runtime carrega o serviço principal a partir da subpasta **`main`**. O caminho recomendado no host é:

- `.../volumes/functions/main/admin-create-user/index.ts`

Se colocar `admin-create-user` **ao mesmo nível** que `main` (irmão de `main`), o URL `/functions/v1/admin-create-user` pode **não** ser encontrado, a menos que altere o argumento `--main-service` (ou a estrutura que o seu painel iContainer espera). **Critério:** um `POST` para `/functions/v1/admin-create-user` deve responder **sem 404**.

Exemplo de teste (substitua o URL e o JWT do manager):

```bash
curl -i -X POST "https://SEU_DOMINIO/functions/v1/admin-create-user" \
  -H "Authorization: Bearer SEU_ACCESS_TOKEN_JWT" \
  -H "Content-Type: application/json" \
  -d "{\"email\":\"teste@exemplo.com\",\"password\":\"senha123\",\"full_name\":\"Teste\"}"
```

### Diagnóstico: lista de pessoas no app gerente

Se no app só aparece o próprio utilizador, o mais provável é o papel em `public.profiles` não ser `manager` para a conta com sessão iniciada (RLS). Consulte e execute as queries em [`supabase/diagnostics/gerente_sync_profiles.sql`](../diagnostics/gerente_sync_profiles.sql).

