# Integração segura: APK (Flutter) ↔ Supabase self-hosted (VPS)

Este projeto tem **2 apps Flutter** (`motorista_app` e `aluno_app`) e um backend **Supabase** (`supabase/`). A forma segura de integrar é:

- **No APK (cliente)**: usar **`SUPABASE_URL` + `SUPABASE_ANON_KEY`** (chave pública) e depender de **RLS** para garantir acesso.
- **Na sua API (outra VPS)**: usar **`SUPABASE_SERVICE_ROLE_KEY`** (segredo) quando precisar de operações privilegiadas/administrativas.

> Regra de ouro: **nunca** colocar `service_role` dentro do APK / Flutter.

---

## Dois ficheiros `.env` diferentes (importante)

Confunda **o `.env` do Docker na VPS** com **o `.env` do Flutter** no PC:

| Onde | Exemplo de conteúdo | Quem usa |
|------|---------------------|----------|
| **VPS** (Supabase self-hosted / `docker compose`) | `PORT=3001`, `DB_PORT=5433`, `REALTIME_PORT=8001`, `AUTH_PORT=9999`, `STORAGE_PORT=5001`, `INFLUXDB_HTTP_PORT=8087` | Servidor e containers |
| **Flutter** (`motorista_app/.env`, `aluno_app/.env`) | `SUPABASE_URL`, `SUPABASE_ANON_KEY`, `GOOGLE_WEB_CLIENT_ID` | APK |

As portas que você definiu no servidor **não entram** no `SUPABASE_URL` do app **quando** você expõe tudo atrás de **HTTPS na porta 443** (recomendado): o cliente usa só o endereço público, por exemplo `https://api-astug.seudominio.com`, e o **reverse proxy** encaminha para a porta interna correta (Kong / API gateway do Supabase).

No repositório há um modelo das portas da VPS em [`scripts/exemplo-env-vps-supabase-portas.env`](../scripts/exemplo-env-vps-supabase-portas.env) (é **referência do servidor**, não copie isso para dentro do Flutter).

### Duas instâncias Supabase na mesma máquina

1. **Duas pastas / dois stacks** (dois `docker compose`), cada um com **conjunto de portas único** (como no seu exemplo para uma instância; na segunda, incremente tudo de novo para não haver conflito — incluindo a porta do **gateway da API** que o app usa).
2. Na frente, use **dois nomes** (recomendado: dois subdomínios), por exemplo:
   - `https://api-projeto-a.seudominio.com` → proxy para o Kong/API da instância A
   - `https://api-projeto-b.seudominio.com` → proxy para o Kong/API da instância B
3. No painel de cada instância, configure **`SITE_URL` / URLs de redirect** coerentes com esse domínio (Auth/OAuth).
4. Neste monorepo, **motorista** e **aluno** normalmente partilham o **mesmo** Supabase; se você quiser **um Supabase por app**, use URLs e `anon` keys diferentes em cada `.env` (o script [`scripts/configurar-supabase-env.ps1`](../scripts/configurar-supabase-env.ps1) aceita `-SupabaseUrlMotorista`, `-SupabaseUrlAluno` e chaves opcionais por app).

---

## Pré-requisitos (VPS do Supabase)

### 1) HTTPS obrigatório (TLS)

O app deve falar com o Supabase via **HTTPS** (certificado válido). Se estiver usando reverse proxy (Nginx/Caddy/Traefik), confirme:

- Certificado válido (ex.: Let's Encrypt)
- HTTP → HTTPS redirect
- Suporte a WebSocket (Realtime) se você usa Realtime

Checklist rápido:
- URL do Supabase deve ser algo como `https://supabase.seudominio.com`
- No celular, abrir essa URL não pode dar erro de certificado.

### Preciso comprar um domínio e configurar DNS para o APK funcionar?

- **Para uso real (produção) e login Google:** é **muito recomendável** ter um **domínio** com DNS a apontar para a VPS e **HTTPS** com certificado válido (ex.: Let's Encrypt). O Android e o fluxo OAuth tratam melhor URLs estáveis com TLS válido do que IP cru ou certificados inválidos.
- **Tecnicamente** não é obrigatório “comprar”: pode usar um domínio que já tenha, um subdomínio gratuito de alguns fornecedores, etc. O que importa é ter um **hostname** público com **HTTPS** confiável para a URL que coloca em `SUPABASE_URL`.
- **Só IP + porta** (ex.: `http://203.0.113.10:8000`) costuma ser **mau** para APK: HTTP fraco, certificado difícil, bloqueios e OAuth. Evite em produção.
- **Resumo:** não é obrigatório “comprar” um domínio novo, mas **precisa** de um nome + TLS adequados para o cliente; comprar um domínio é o caminho mais simples.

### 2) URLs que você vai precisar do Supabase

Você vai usar no app:
- **`SUPABASE_URL`**: URL pública do Supabase (API)
- **`SUPABASE_ANON_KEY`**: chave `anon` (pública)

Você vai usar só na API (servidor):
- **`SUPABASE_SERVICE_ROLE_KEY`**: chave `service_role` (segredo)

### 3) Segurança no banco (RLS)

Confirme que suas tabelas sensíveis estão com:
- RLS **habilitado**
- Policies corretas por `auth.uid()`

Neste repo, isso normalmente vem em `supabase/migrations/` (schema + RLS).

---

## Integração nos apps Flutter (APK)

### 4) Preencher `.env` (motorista e aluno)

Você tem:
- `motorista_app/.env` e `motorista_app/.env.example`
- `aluno_app/.env` e `aluno_app/.env.example`

Os campos mínimos:

```env
SUPABASE_URL=https://supabase.seudominio.com
SUPABASE_ANON_KEY=eyJhbGciOi...
GOOGLE_WEB_CLIENT_ID=123...apps.googleusercontent.com
```

**Recomendação forte:**
- Não comitar `.env` (deixe no `.gitignore`).
- Use `.env.example` só como modelo, sem chaves reais.

### 5) (Opcional, recomendado) Inject via CI / build (sem `.env` no repo)

Em builds automatizados, você pode passar:

- `--dart-define=SUPABASE_URL=...`
- `--dart-define=SUPABASE_ANON_KEY=...`
- `--dart-define=GOOGLE_WEB_CLIENT_ID=...`

E adaptar o bootstrap para ler `String.fromEnvironment` quando não existir `.env`.

---

## Integração com a sua API em outra VPS (arquitetura segura)

### 6) Quando usar API separada

Use sua API (servidor) quando você precisar de:
- Rotinas administrativas (ex.: gerar relatórios, conciliar pagamentos, tarefas cron)
- Integrações com terceiros (WhatsApp, e-mail, gateways)
- Operações que exigem `service_role`

### 7) Fluxo recomendado (cliente → API → Supabase)

1. O app faz login no Supabase (Auth).
2. O app chama sua API passando o **JWT do usuário** (access token do Supabase) no header:
   - `Authorization: Bearer <access_token>`
3. Sua API **valida o JWT** (assinatura e claims) e só então executa:
   - chamadas ao Supabase com **anon key** (atuando como usuário), ou
   - chamadas com **service_role** (apenas quando necessário)

**Importante:** se sua API usar `service_role`, aplique autorização extra (role/claims no seu banco) antes de operações sensíveis.

---

## Hardening (recomendado)

### 8) Proteções do lado Supabase

- **Desabilitar signup aberto** se não for necessário.
- **Configurar redirects** corretos do OAuth (Google) para Android/iOS.
- **Rotacionar chaves** se suspeitar vazamento.
- **Limitar privilégios**: nunca depender de “segurança por segredo no app”; sempre RLS.

### 9) Proteções do lado rede

- Firewall permitindo só portas necessárias (80/443; e as internas entre containers se aplicável).
- Se expor Postgres, idealmente **não expor** publicamente.
- Backups automáticos do banco.

---

## Diagnóstico de `/rest/v1` (REST / PostgREST)

O SDK Flutter chama `SUPABASE_URL` + `/rest/v1/...` através do **gateway** (no self-hosted: **Kong** → **PostgREST**). Se algo falhar, use o script do repositório (com a mesma URL e `anon` key do `.env`):

```powershell
.\scripts\check-supabase-rest.ps1 -BaseUrl "https://seu-host" -AnonKey "eyJ..."
```

O script mostra o código HTTP, o corpo quando disponível e, em **401**, avisa se o JWT da chave `anon` já **expirou** (a `SUPABASE_ANON_KEY` é um JWT; não é um segredo opaco fixo).

| Sintoma | Causa provável | O que fazer |
|--------|----------------|-------------|
| **401** / `Unauthorized` | Chave `anon` errada, JWT **expirado**, ou `JWT_SECRET` desalinhado entre Auth e PostgREST (self-hosted) | Copiar chaves novas em Studio → **Settings** → **API** (ou ficheiros gerados no stack); no servidor, alinhar `JWT_SECRET` / `PGRST_JWT_SECRET` e reiniciar; se as chaves do painel expiram em ~1 h, reveja `JWT_EXPIRY` no `.env` do **Docker na VPS** (valor muito baixo gera JWTs de API curtos) |
| **404** em `/rest/v1` | Proxy sem rota para PostgREST, ou URL base errada | Garantir que `SUPABASE_URL` é o **API gateway** (HTTPS público), não só Postgres; em self-hosted, confirmar rota Kong para `/rest/v1/` (ver documentação oficial do compose) |
| **502** / **503** / `PGRST002` | PostgREST não liga ao PostgreSQL | Verificar `PGRST_DB_URI`, saúde do contentor `db`, rede entre serviços |
| **200** mas sem dados / permissão negada | **RLS** ou policies | Ajustar migrations em `supabase/migrations/` e políticas por `auth.uid()` |

Referência de arquitetura (self-hosted): Kong recebe `https://host/rest/v1/...`, remove o prefixo e encaminha para o PostgREST.

---

## Teste rápido (fim-a-fim)

1. Atualize `.env` dos dois apps.
2. Rode:
   - `cd motorista_app; flutter pub get; flutter run`
   - `cd aluno_app; flutter pub get; flutter run`
3. Faça login e valide:
   - leitura/escrita em tabelas protegidas (RLS ok)
   - realtime (se usado) conecta sem erros

Se algo falhar, os 3 culpados mais comuns são:
- URL errada (ou sem HTTPS)
- `anon key` incorreta (ou projeto errado)
- policies RLS não permitindo a operação

