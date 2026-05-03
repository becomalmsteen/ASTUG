// Supabase Edge Function: admin-assign-student-route
// Atribui uma rota a um aluno (server-side).

import { createClient } from "https://esm.sh/@supabase/supabase-js@2.49.1";

type Payload = {
  user_id?: string;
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

  const { data: prof, error: profErr } = await admin
    .from("profiles")
    .select("role")
    .eq("id", caller.user.id)
    .maybeSingle();
  if (profErr) return json({ error: String(profErr) }, 500);
  if (!prof || prof.role !== "manager") return json({ error: "Access denied" }, 403);

  const body = (await req.json().catch(() => ({}))) as Payload;
  const userId = (body.user_id ?? "").trim();
  const routeId = (body.route_id ?? "").trim();
  if (!isUuid(userId)) return json({ error: "Invalid user_id" }, 400);
  if (!isUuid(routeId)) return json({ error: "Invalid route_id" }, 400);

  const { data: route, error: routeErr } = await admin
    .from("routes")
    .select("id")
    .eq("id", routeId)
    .maybeSingle();
  if (routeErr) return json({ error: routeErr.message }, 500);
  if (!route) return json({ error: "Route not found" }, 400);

  // 1 aluno só pode ter 1 rota no app: remove vínculos antigos.
  const del = await admin.from("route_students").delete().eq("user_id", userId);
  if (del.error) return json({ error: del.error.message }, 500);

  const ins = await admin.from("route_students").insert({
    route_id: routeId,
    user_id: userId,
  });
  if (ins.error) return json({ error: ins.error.message }, 500);

  return json({ ok: true, route_id: routeId, user_id: userId }, 200);
});

