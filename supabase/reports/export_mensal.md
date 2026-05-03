# Exportação mensal de presenças

Os dados já estão em PostgreSQL (`presence_answers`, `presence_sessions`). A vista `public.v_presence_export_detail` junta rota, cidade e perfil do aluno para CSV.

## No SQL Editor (Supabase / psql)

Exemplo para um mês (ajuste o intervalo):

```sql
SELECT *
FROM public.v_presence_export_detail
WHERE reference_month >= '2026-04-01'::date
  AND reference_month < '2026-05-01'::date
ORDER BY session_started_at, student_email;
```

Para exportar só respostas positivas:

```sql
SELECT *
FROM public.v_presence_export_detail
WHERE reference_month = '2026-04-01'::date
  AND answer = true
ORDER BY student_email;
```

## Próximos passos (produção)

- **Edge Function** ou **cron** na VPS: executar `COPY (...)` para ficheiro ou gerar XLSX e enviar para Supabase Storage.
- **Nunca** usar a `service_role` em apps móveis; relatórios administrativos ficam no servidor ou painel.
