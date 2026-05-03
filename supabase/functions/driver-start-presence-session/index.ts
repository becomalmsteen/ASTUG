// Supabase Edge Function: driver-start-presence-session
// Motorista inicia uma sessão de presença e dispara avisos aos alunos da rota.

import { createClient } from "https://esm.sh/@supabase/supabase-js@2.49.1";

type Payload = {
  route_id?: string;
};

function json(data: unknown, status = 200) {
  return new Response(JSON.stringify(data), {
    status,
    headers: { "Content-Type": "application/json; charset=utf-8" },
  });
}

function isUuid(v: string) {
  return /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(v);
}

Deno.serve(async (req) => {
  if (req.method !== "POST") return new Response("Method not allowed", { status: 405 });

  const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
  if (!supabaseUrl || !serviceRoleKey) {
    return json({ error: "Missing SUPABASE_URL or SUPABASE_SERVICE_ROLE_KEY" }, 500);
  }

  const authHeader = req.headers.get("Authorization") ?? "";
  const jwt = authHeader.startsWith("Bearer ") ? authHeader.slice(7) : "";
  if (!jwt) return json({ error: "Missing bearer token" }, 401);

  const admin = createClient(supabaseUrl, serviceRoleKey, { auth: { persistSession: false } });

  const { data: caller, error: callerErr } = await admin.auth.getUser(jwt);
  if (callerErr || !caller?.user) return json({ error: "Invalid token" }, 401);

  const body = (await req.json().catch(() => ({}))) as Payload;
  const routeId = (body.route_id ?? "").trim();
  if (!isUuid(routeId)) return json({ error: "Invalid route_id" }, 400);

  // Regra B: apenas 1 sessão por rota por dia (UTC).
  // Se o motorista clicar várias vezes, reutilizamos a sessão do dia (sem spam).
  const now = new Date();
  const dayStart = new Date(Date.UTC(now.getUTCFullYear(), now.getUTCMonth(), now.getUTCDate(), 0, 0, 0));
  const dayEnd = new Date(Date.UTC(now.getUTCFullYear(), now.getUTCMonth(), now.getUTCDate() + 1, 0, 0, 0));

  const { data: prof, error: profErr } = await admin
    .from("profiles")
    .select("role, full_name")
    .eq("id", caller.user.id)
    .maybeSingle();
  if (profErr) return json({ error: profErr.message }, 500);
  const role = prof?.role as string | undefined;
  const isManager = role === "manager";

  if (!isManager) {
    const { data: rd, error: rdErr } = await admin
      .from("route_drivers")
      .select("route_id")
      .eq("route_id", routeId)
      .eq("user_id", caller.user.id)
      .limit(1)
      .maybeSingle();
    if (rdErr) return json({ error: rdErr.message }, 500);
    if (!rd) {
      return json({ error: "Motorista não atribuído a esta rota" }, 403);
    }
  }

  // Reutiliza sessão aberta de hoje (se existir).
  const { data: existing, error: exErr } = await admin
    .from("presence_sessions")
    .select("id, started_at")
    .eq("route_id", routeId)
    .gte("started_at", dayStart.toISOString())
    .lt("started_at", dayEnd.toISOString())
    .is("closed_at", null)
    .order("started_at", { ascending: false })
    .limit(1)
    .maybeSingle();
  if (exErr) return json({ error: exErr.message }, 500);

  const reused = !!existing?.id;

  // Cria sessão aberta (o aluno escuta via Realtime) apenas se não houver hoje.
  const sess = reused
    ? existing
    : (await admin
        .from("presence_sessions")
        .insert({ route_id: routeId, driver_id: caller.user.id })
        .select("id, started_at")
        .single());

  if (!reused) {
    const sessErr = (sess as { error?: { message: string } }).error;
    if (sessErr) return json({ error: sessErr.message }, 500);
  }

  const sessionId = reused ? (existing!.id as string) : ((sess as { data: { id: string } }).data.id);

  // Lista alunos da rota e cria avisos.
  const { data: students, error: stErr } = await admin
    .from("route_students")
    .select("user_id")
    .eq("route_id", routeId);
  if (stErr) return json({ error: stErr.message }, 500);

  const title = "Você vai hoje?";
  // Corpo curto: só a pergunta + token da sessão (o app esconde o token).
  const bodyMsg = `Você vai hoje?\n#SID:${sessionId}`;
  const rows = (students ?? []).map((r) => ({
    user_id: r.user_id,
    title,
    body: bodyMsg,
  }));

  // Não reenviar avisos se já existe sessão hoje (evita duplicar avisos).
  if (!reused && rows.length > 0) {
    const { error: notifErr } = await admin.from("app_notifications").insert(rows);
    if (notifErr) return json({ error: notifErr.message, session_id: sessionId }, 500);
  }

  return json(
    {
      ok: true,
      session_id: sessionId,
      notified: reused ? 0 : rows.length,
      reused,
    },
    200,
  );
});

