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

