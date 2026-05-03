// Supabase Edge Function: admin-create-user
// Cria um utilizador no Auth (server-side) para uso no app gerente.
//
// Requisitos:
// - Deploy via Supabase CLI
// - Configurar variáveis de ambiente no projeto:
//   SUPABASE_URL
//   SUPABASE_SERVICE_ROLE_KEY
//
// Segurança:
// - Esta função valida se o chamador tem role=manager em public.profiles.
// - A service_role key NUNCA vai para o app.

import { createClient } from "https://esm.sh/@supabase/supabase-js@2.49.1";

type Payload = {
  email?: string;
  password?: string;
  full_name?: string | null;
  /** Apenas student | driver | both (nunca manager por aqui). */
  role?: string;
};

Deno.serve(async (req) => {
  if (req.method !== "POST") {
    return new Response("Method not allowed", { status: 405 });
  }

  const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
  if (!supabaseUrl || !serviceRoleKey) {
    return Response.json(
      { error: "Missing SUPABASE_URL or SUPABASE_SERVICE_ROLE_KEY" },
      { status: 500 },
    );
  }

  const authHeader = req.headers.get("Authorization") ?? "";
  const jwt = authHeader.startsWith("Bearer ") ? authHeader.slice(7) : "";
  if (!jwt) {
    return Response.json({ error: "Missing bearer token" }, { status: 401 });
  }

  const anonClient = createClient(supabaseUrl, serviceRoleKey, {
    auth: { persistSession: false },
  });

  // Descobre o chamador (usando o JWT do cliente).
  const { data: caller, error: callerErr } = await anonClient.auth.getUser(jwt);
  if (callerErr || !caller?.user) {
    return Response.json({ error: "Invalid token" }, { status: 401 });
  }

  // Valida se é manager.
  const { data: prof, error: profErr } = await anonClient
    .from("profiles")
    .select("role")
    .eq("id", caller.user.id)
    .maybeSingle();
  if (profErr) {
    return Response.json({ error: String(profErr) }, { status: 500 });
  }
  if (!prof || prof.role !== "manager") {
    return Response.json({ error: "Access denied" }, { status: 403 });
  }

  const body = (await req.json().catch(() => ({}))) as Payload;
  const email = (body.email ?? "").trim().toLowerCase();
  const password = body.password ?? "";
  const fullName = body.full_name ?? null;
  const rawRole = (body.role ?? "student").trim().toLowerCase();
  if (rawRole === "manager") {
    return Response.json(
      { error: "Manager role cannot be set via this function" },
      { status: 400 },
    );
  }
  const astugRole =
    rawRole === "student" || rawRole === "driver" || rawRole === "both"
      ? rawRole
      : "student";

  if (!email || !email.includes("@")) {
    return Response.json({ error: "Invalid email" }, { status: 400 });
  }
  if (!password || password.length < 6) {
    return Response.json({ error: "Invalid password" }, { status: 400 });
  }

  const user_metadata: Record<string, string> = { astug_role: astugRole };
  if (fullName) user_metadata.full_name = fullName;

  const { data, error } = await anonClient.auth.admin.createUser({
    email,
    password,
    email_confirm: true,
    user_metadata,
  });

  if (error) {
    return Response.json({ error: String(error.message ?? error) }, { status: 400 });
  }

  const uid = data.user?.id ?? null;
  if (!uid) {
    return Response.json({ error: "Auth did not return user id" }, { status: 500 });
  }

  // Garante linha em public.profiles (insert ou update) — mais fiável que
  // depender só do trigger ou do upsert em alguns PostgREST self-hosted.
  const displayName = fullName?.trim() ? fullName.trim() : "Usuário";
  const profileRow = {
    id: uid,
    email,
    full_name: displayName,
    role: astugRole,
  };

  const ins = await anonClient.from("profiles").insert(profileRow);
  if (ins.error) {
    const code = (ins.error as { code?: string }).code;
    if (code === "23505") {
      const upd = await anonClient
        .from("profiles")
        .update({
          email,
          full_name: displayName,
          role: astugRole,
        })
        .eq("id", uid);
      if (upd.error) {
        return Response.json(
          {
            error: `Profile sync failed (update after duplicate): ${upd.error.message}`,
            user_id: uid,
          },
          { status: 500 },
        );
      }
    } else {
      return Response.json(
        {
          error: `User created in Auth but profile insert failed: ${ins.error.message}`,
          user_id: uid,
        },
        { status: 500 },
      );
    }
  }

  const { data: verify, error: verErr } = await anonClient
    .from("profiles")
    .select("id")
    .eq("id", uid)
    .maybeSingle();
  if (verErr || !verify) {
    return Response.json(
      {
        error: `Profile row missing after sync (verify): ${verErr?.message ?? "no row"}`,
        user_id: uid,
      },
      { status: 500 },
    );
  }

  return Response.json({ user_id: uid }, { status: 200 });
});

