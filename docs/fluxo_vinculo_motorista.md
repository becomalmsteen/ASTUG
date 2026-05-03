# Fluxo atualizado: vínculo motorista ↔ rota (gerente)

## Onde grava

- **Tabela alvo**: `public.route_drivers` (`route_id`, `user_id`, `bus_index`)
- **App motorista** lê por `user_id` (sessão atual) e mostra:
  - **sem rota** quando **não existe linha** em `route_drivers` para `auth.uid()`

## Caminhos no app gerente (estado atual do código)

### 1) Gestão de rotas → cartão **Nova rota**

- Se escolher motorista(s) nos dropdowns (não “— nenhum —”), chama:
  - **`rpc('assign_route_driver', { p_route_id, p_user_id, p_bus_index })`** (uma vez por motorista)
- Se deixar ambos em “nenhum”: a rota é criada, mas **sem** vínculo em `route_drivers`.

Arquivos:
- `gerente_app/lib/screens/routes_list_screen.dart`

### 2) Pessoas → criar/editar motorista → **Guardar**

- Se a rota do motorista estiver definida (não “— sem rota —”): chama
  - **`rpc('assign_route_driver', { p_route_id, p_user_id, p_bus_index })`**
- Se a rota estiver vazia: mantém o motorista **sem rota** e remove vínculo anterior (limpa `route_drivers` para esse `user_id`).

Arquivos:
- `gerente_app/lib/screens/people_screen.dart`

### 3) Rotas existentes / detalhe da rota

- Trocar/Atribuir motorista chama:
  - **`rpc('assign_route_driver', ...)`**

Arquivos:
- `gerente_app/lib/screens/routes_list_screen.dart` (`_switchDriver`)
- `gerente_app/lib/screens/route_detail_screen.dart` (`_addDriver`)

## Funções/SQL necessárias no servidor

- **RPC** `public.assign_route_driver(p_route_id uuid, p_user_id uuid, p_bus_index int)`
  - Faz limpeza + insert de forma atómica (evita 23505)
  - Migração: `supabase/migrations/20260429100001_assign_route_driver_rpc.sql`
- **Helper** `public.is_astug_manager()`
  - Usada para políticas RLS de gestão em `route_drivers` (reduz 42501)
  - Migração: `supabase/migrations/20260429000001_route_drivers_manager_rls_helper.sql`

## Como validar rapidamente “por que o motorista não recebe rota”

1. Em Supabase (Table Editor): existe linha em `route_drivers` com `user_id` = **id do motorista logado** e `route_id` = rota esperada?
2. Os apps (gerente/motorista) estão apontando para o **mesmo** projeto Supabase (`.env`)?
3. No motorista: “Atualizar” (invalidate do provider) ou reiniciar sessão/app após o vínculo.

