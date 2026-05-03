// Supabase Edge Function: admin-list-profiles
// GET /functions/v1/admin-list-profiles
// Lista perfis (server-side) para o app gerente sem depender de RLS no client.

import { createClient } from "https://esm.sh/@supabase/supabase-js@2.49.1";

function json(data: unknown, status = 200) {
  return new Response(JSON.stringify(data), {
    status,
    headers: { "Content-Type": "application/json; charset=utf-8" },
  });
}

Deno.serve(async (req) => {
  // `functions.invoke(...)` em alguns SDKs usa POST por padrão.
  // Aceitamos GET e POST para evitar "Method not allowed" no app.
  if (req.method !== "GET" && req.method !== "POST") {
    return new Response("Method not allowed", { status: 405 });
  }

  const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
  if (!supabaseUrl || !serviceRoleKey) {
    return json({ error: "Missing SUPABASE_URL or SUPABASE_SERVICE_ROLE_KEY" }, 500);
  }

  const authHeader = req.headers.get("Authorization") ?? "";
  const jwt = authHeader.startsWith("Bearer ") ? authHeader.slice(7) : "";
  if (!jwt) return json({ error: "Missing bearer token" }, 401);

  const admin = createClient(supabaseUrl, serviceRoleKey, { auth: { persistSession: false } });

  // Quem chamou?
  const { data: caller, error: callerErr } = await admin.auth.getUser(jwt);
  if (callerErr || !caller?.user) return json({ error: "Invalid token" }, 401);

  // Só manager pode listar.
  const { data: prof, error: profErr } = await admin
    .from("profiles")
    .select("role")
    .eq("id", caller.user.id)
    .maybeSingle();
  if (profErr) return json({ error: String(profErr) }, 500);
  if (!prof || prof.role !== "manager") return json({ error: "Access denied" }, 403);

  const url = new URL(req.url);
  const role = (url.searchParams.get("role") ?? "").trim().toLowerCase();
  const limitRaw = url.searchParams.get("limit") ?? "500";
  const limit = Math.max(1, Math.min(2000, Number(limitRaw) || 500));

  let q = admin
    .from("profiles")
    .select("id,email,full_name,role,phone,school_name,address_text,city_id,created_at,updated_at")
    .order("email")
    .limit(limit);

  if (role) q = q.eq("role", role);

  const { data, error } = await q;
  if (error) return json({ error: error.message ?? String(error) }, 500);

  return json({ rows: data ?? [] }, 200);
});

