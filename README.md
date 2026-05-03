# ASTUG — Transporte escolar

Três aplicativos Flutter (**gerente de rota**, **motorista** e **aluno**), backend **Supabase** (PostgreSQL + Auth + Realtime + RLS), com mapas via **flutter_map**, **geolocator**, **flutter_map_location_marker**, **flutter_map_tile_caching** e seleção de endereço no aluno com **location_picker_flutter_map**.

## Estrutura

- [gerente_app/](gerente_app/) — gestão de cidades, rotas, atribuição de motoristas (ônibus 1/2) e alunos; requer `role = manager` em `public.profiles`.
- [motorista_app/](motorista_app/) — mapa (GPS + outros ônibus na mesma cidade), lotação 45 lugares, “Qt Alunos”, chats, notificações.
- [aluno_app/](aluno_app/) — mapa do ônibus (dropdown Ônibus 1 / 2), presença “Você vai hoje?”, chat, configurações com picker no mapa.
- [packages/astug_core/](packages/astug_core/) — inicialização FMTC (cache de tiles) e widget de mapa partilhado.
- [supabase/migrations/](supabase/migrations/) — schema SQL, RLS e dados demo.
- [supabase/reports/](supabase/reports/) — notas e SQL de exemplo para **exportação mensal** (substitui XML só no cliente).
- Cada app expõe o cliente em [`lib/core/supabase.dart`](motorista_app/lib/core/supabase.dart) após `Supabase.initialize` em `main.dart`.

## Supabase na VPS (self-host)

1. Aplique as migrações no projeto (SQL Editor ou `supabase db push` se usar CLI apontando para o host).
2. No painel Auth, ative o provedor **Google** e configure URLs de redirect dos apps.
3. Copie a **URL** do projeto e a **anon key** para os ficheiros `.env` (ver abaixo) ou use `--dart-define` em CI/build.

## Variáveis de ambiente

Em [gerente_app/.env](gerente_app/.env), [motorista_app/.env](motorista_app/.env) e [aluno_app/.env](aluno_app/.env) (use os `.env.example` como modelo):

- `SUPABASE_URL` — URL da API do Supabase na VPS.
- `SUPABASE_ANON_KEY` — chave pública `anon`.
- `GOOGLE_WEB_CLIENT_ID` — ID do cliente **Web** (OAuth 2.0) no Google Cloud; necessário para o **id_token** usado com o Supabase no Android/iOS.

**Alternativa ao `.env` (CI / flavors):** os mesmos valores podem ser injetados com `--dart-define=SUPABASE_URL=...` e `--dart-define=SUPABASE_ANON_KEY=...` se adaptar `main.dart` para ler `String.fromEnvironment` quando o `.env` não existir.

Configure também o **Google Sign-In** nativo (por exemplo `google-services.json` no Android e URL schemes no iOS) conforme a documentação do plugin.

## Relatórios mensais (capacidade / presenças)

Os dados ficam em PostgreSQL; não dependem de XML no telemóvel. Consulte [supabase/reports/export_mensal.md](supabase/reports/export_mensal.md) e a vista `public.v_presence_export_detail` criada na migração `20250418000002_reporting_views.sql`.

### Relatório on-demand no app gerente

A aba **Relatório** no [gerente_app/](gerente_app/) permite escolher mês + cidade/rota e gera um ficheiro `.xlsx` partilhável (pacotes `excel`, `path_provider` e `share_plus`; sem servidor intermédio).

### Agendar envio automático no dia 30 (futuro, opcional)

Quando quiseres automatizar o envio mensal, a base é **`pg_cron`** (já vem no Supabase) mais uma **Edge Function** que gera o ficheiro e envia por e-mail/Storage. Passos de referência:

1. Ative a extensão `pg_cron` no projeto Supabase (`create extension if not exists pg_cron;`).
2. Crie uma Edge Function (ex.: `monthly_report`) que:
   - Consulta `public.v_presence_export_detail` do mês anterior.
   - Gera CSV/XLSX.
   - Envia para o e-mail do gerente (SMTP) ou guarda em `storage.objects`.
3. Agende no cron:

   ```sql
   select cron.schedule(
     'astug_monthly_report',
     '0 9 30 * *',
     $$ select net.http_post(
          url := 'https://<project>.functions.supabase.co/monthly_report',
          headers := jsonb_build_object('Authorization', 'Bearer <service_role>')
        ); $$
   );
   ```

4. Em alternativa puramente SQL: agenda um `INSERT INTO storage.objects` com CSV gerado via `copy ... to program` (requer self-host com permissões mais amplas).

Este fluxo **não está implementado** — o gerente pode baixar o `.xlsx` manualmente sempre que precisar.

## Banco offline (discussão)

- **motorista_app**: principal candidato; ficar sem sinal impede `upsert` em `bus_positions`. Sugerido acrescentar uma fila local (`drift` ou `sqflite`) de posições com `updated_at` para reenvio quando a rede voltar.
- **aluno_app**: útil para cache de última posição do ônibus e chat offline (`shared_preferences` ou `drift`). Tiles do mapa já são cacheados por `flutter_map_tile_caching`.
- **gerente_app**: leitura esporádica — não precisa de offline por agora.

Ainda não está implementado; o roadmap recomendado é começar só no motorista_app.

## Conta gerente (`manager`)

Após aplicar a migração que adiciona o valor `manager` ao enum `user_role`, promova um utilizador no SQL (ou no app **Pessoas**, se já tiver outro gerente):

`UPDATE public.profiles SET role = 'manager' WHERE lower(email) = 'seu@email.com';`

Esse utilizador acede ao [gerente_app/](gerente_app/) com o mesmo Supabase Auth que os outros apps.

## Utilizador de teste `cursofnde@gmail.com`

Na migração, o trigger `handle_new_user`:

- Atribui `role = 'both'` quando o e-mail (minúsculas) é `cursofnde@gmail.com`, para o **mesmo login** servir de teste no app motorista e no app aluno.
- Liga esse utilizador à **Rota Demo** como motorista (ônibus 1) e como aluno.

**Requisito:** o primeiro registo tem de ser com esse e-mail (normalmente via **Google**). Se já existir utilizador criado antes da migração, pode ser preciso ajustar manualmente a linha em `public.profiles` e as tabelas `route_drivers` / `route_students`.

Para testes só com **e-mail e senha**, crie o utilizador no painel Auth (e-mail/senha) com `cursofnde@gmail.com` e confirme o e-mail; o trigger aplica o mesmo comportamento.

## Comandos úteis

```bash
cd gerente_app && flutter run
cd motorista_app && flutter run
cd aluno_app && flutter run
```

Os alvos são **Android** e **iOS** (não há suporte a desktop Windows neste repositório).

## Notas

- **Tiles OSM:** uso de `https://tile.openstreetmap.org/...`; respeite a [política de uso](https://operations.osmfoundation.org/policies/tiles/) (User-Agent já enviado pelo `TileLayer`).
- **Licença:** `flutter_map_tile_caching` usa **GPL-3.0**; avalie compatibilidade com o teu modelo de distribuição.
