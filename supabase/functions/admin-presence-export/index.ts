// Supabase Edge Function: admin-presence-export
// Exporta linhas do relatório (server-side) ignorando RLS do client.

import { createClient } from "https://esm.sh/@supabase/supabase-js@2.49.1";

type Payload = {
  start?: string; // ISO
  end?: string; // ISO
  route_id?: string | null;
};

function json(data: unknown, status = 200) {
  return new Response(JSON.stringify(data), {
    status,
    headers: { "Content-Type": "application/json; charset=utf-8" },
  });
}

function isIso(v: string) {
  const t = Date.parse(v);
  return Number.isFinite(t);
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

  const { data: prof, error: profErr } = await admin
    .from("profiles")
    .select("role")
    .eq("id", caller.user.id)
    .maybeSingle();
  if (profErr) return json({ error: profErr.message }, 500);
  if (!prof || prof.role !== "manager") return json({ error: "Access denied" }, 403);

  const body = (await req.json().catch(() => ({}))) as Payload;
  const start = (body.start ?? "").trim();
  const end = (body.end ?? "").trim();
  const routeId = (body.route_id ?? "").trim();

  if (!start || !end || !isIso(start) || !isIso(end)) {
    return json({ error: "Invalid start/end" }, 400);
  }
  if (routeId && !isUuid(routeId)) return json({ error: "Invalid route_id" }, 400);

  let q = admin
    .from("v_presence_export_detail")
    .select(
      "student_id,student_name,student_email,school_name,route_id,route_name,itinerario_id,itinerario_nome,city_name,answer,session_id,session_started_at",
    )
    .gte("session_started_at", start)
    .lt("session_started_at", end)
    .order("session_started_at", { ascending: true })
    .limit(50000);

  if (routeId) q = q.eq("route_id", routeId);

  const { data, error } = await q;
  if (error) return json({ error: error.message ?? String(error) }, 500);
  return json({ rows: data ?? [] }, 200);
});

