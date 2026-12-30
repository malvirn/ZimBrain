import { createClient } from "npm:@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

function jsonResponse(body: unknown, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return jsonResponse({ error: "Method not allowed" }, 405);

  try {
    const supabaseUrl = Deno.env.get("SUPABASE_URL");
    const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
    const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
    if (!supabaseUrl || !anonKey || !serviceRoleKey) {
      return jsonResponse({ error: "Server configuration is incomplete" }, 500);
    }

    const authorization = req.headers.get("Authorization");
    if (!authorization) return jsonResponse({ error: "Authentication required" }, 401);

    const authClient = createClient(supabaseUrl, anonKey, {
      global: { headers: { Authorization: authorization } },
      auth: { persistSession: false, autoRefreshToken: false },
    });
    const { data: authData, error: authError } = await authClient.auth.getUser();
    if (authError || !authData.user) return jsonResponse({ error: "Invalid session" }, 401);

    const body = await req.json();
    const attemptId = String(body.attempt_id ?? "");
    const answers = body.answers;
    if (!/^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(attemptId)) {
      return jsonResponse({ error: "Invalid quiz attempt" }, 400);
    }
    if (!Array.isArray(answers) || answers.length < 1 || answers.length > 50 ||
        answers.some((answer: unknown) => answer !== null && typeof answer !== "string")) {
      return jsonResponse({ error: "Invalid quiz answers" }, 400);
    }

    const serviceClient = createClient(supabaseUrl, serviceRoleKey, {
      auth: { persistSession: false, autoRefreshToken: false },
    });
    const { data, error } = await serviceClient.rpc("submit_quiz_attempt", {
      p_user_id: authData.user.id,
      p_attempt_id: attemptId,
      p_answers: answers,
      p_quiz_name: typeof body.name === "string" ? body.name.slice(0, 32) : "Random",
    });

    if (error) {
      console.error("Quiz submission rejected", error.message);
      return jsonResponse({ error: "Quiz could not be submitted. It may have expired or already been submitted." }, 409);
    }

    return jsonResponse(data);
  } catch (error) {
    console.error("submit-quiz failed", error);
    return jsonResponse({ error: "Unable to submit quiz" }, 500);
  }
});