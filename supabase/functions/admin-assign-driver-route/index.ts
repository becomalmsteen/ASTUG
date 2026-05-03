// Supabase Edge Function: admin-assign-driver-route
// Atribui uma rota/ônibus a um motorista (server-side).

import { createClient } from "https://esm.sh/@supabase/supabase-js@2.49.1";

type Payload = {
  user_id?: string;
  route_id?: string;
  bus_index?: number;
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
  const busIndex = body.bus_index ?? 1;

  if (!isUuid(userId)) return json({ error: "Invalid user_id" }, 400);
  if (!isUuid(routeId)) return json({ error: "Invalid route_id" }, 400);
  if (busIndex !== 1 && busIndex !== 2) return json({ error: "Invalid bus_index" }, 400);

  // Confirma que a rota existe (evita FK 23503).
  const { data: route, error: routeErr } = await admin
    .from("routes")
    .select("id")
    .eq("id", routeId)
    .maybeSingle();
  if (routeErr) return json({ error: routeErr.message }, 500);
  if (!route) return json({ error: "Route not found" }, 400);

  // Substitui atribuições (respeita UNIQUE(route_id, bus_index)).
  const del1 = await admin.from("route_drivers").delete().eq("user_id", userId);
  if (del1.error) return json({ error: del1.error.message }, 500);

  const del2 = await admin
    .from("route_drivers")
    .delete()
    .eq("route_id", routeId)
    .eq("bus_index", busIndex);
  if (del2.error) return json({ error: del2.error.message }, 500);

  const ins = await admin.from("route_drivers").insert({
    route_id: routeId,
    user_id: userId,
    bus_index: busIndex,
  });
  if (ins.error) return json({ error: ins.error.message }, 500);

  return json({ ok: true, route_id: routeId, user_id: userId, bus_index: busIndex }, 200);
});

