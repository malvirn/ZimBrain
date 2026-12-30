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

function decodeBase64(value: unknown): string {
  const binary = atob(String(value ?? ""));
  const bytes = Uint8Array.from(binary, (character) => character.charCodeAt(0));
  return new TextDecoder().decode(bytes);
}

function encodeBase64(value: string): string {
  const bytes = new TextEncoder().encode(value);
  let binary = "";
  for (const byte of bytes) binary += String.fromCharCode(byte);
  return btoa(binary);
}

function shuffle<T>(items: T[]): T[] {
  const result = [...items];
  for (let i = result.length - 1; i > 0; i--) {
    const random = new Uint32Array(1);
    crypto.getRandomValues(random);
    const j = random[0] % (i + 1);
    [result[i], result[j]] = [result[j], result[i]];
  }
  return result;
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
    const amount = Number(body.amount ?? 10);
    if (!Number.isInteger(amount) || amount < 1 || amount > 50) {
      return jsonResponse({ error: "Question count must be between 1 and 50" }, 400);
    }

    const url = new URL("https://opentdb.com/api.php");
    url.searchParams.set("amount", String(amount));
    url.searchParams.set("encode", "base64");
    if (body.category != null) url.searchParams.set("category", String(body.category));
    if (body.difficulty != null) {
      if (!["easy", "medium", "hard"].includes(String(body.difficulty))) {
        return jsonResponse({ error: "Invalid difficulty" }, 400);
      }
      url.searchParams.set("difficulty", String(body.difficulty));
    }
    if (body.type != null) {
      if (!["multiple", "boolean"].includes(String(body.type))) {
        return jsonResponse({ error: "Invalid question type" }, 400);
      }
      url.searchParams.set("type", String(body.type));
    }
    if (body.token != null && String(body.token).length <= 128) {
      url.searchParams.set("token", String(body.token));
    }

    const triviaResponse = await fetch(url, { headers: { Accept: "application/json" } });
    if (!triviaResponse.ok) return jsonResponse({ error: "Quiz provider is unavailable" }, 502);
    const trivia = await triviaResponse.json();
    if (trivia.response_code !== 0 || !Array.isArray(trivia.results) || trivia.results.length === 0) {
      return jsonResponse({ error: "No questions are available for those settings", code: trivia.response_code }, 422);
    }

    const storedQuestions = trivia.results.map((encodedQuestion: Record<string, unknown>) => {
      const question = {
        type: decodeBase64(encodedQuestion.type),
        difficulty: decodeBase64(encodedQuestion.difficulty),
        category: decodeBase64(encodedQuestion.category),
        question: decodeBase64(encodedQuestion.question),
        correct_answer: decodeBase64(encodedQuestion.correct_answer),
        incorrect_answers: Array.isArray(encodedQuestion.incorrect_answers)
          ? encodedQuestion.incorrect_answers.map(decodeBase64)
          : [],
      };
      return {
        ...question,
        answers: shuffle([...question.incorrect_answers, question.correct_answer]),
      };
    });

    const attemptId = crypto.randomUUID();
    const serviceClient = createClient(supabaseUrl, serviceRoleKey, {
      auth: { persistSession: false, autoRefreshToken: false },
    });
    const { error: insertError } = await serviceClient.rpc("create_quiz_attempt", {
      p_attempt_id: attemptId,
      p_user_id: authData.user.id,
      p_questions: storedQuestions,
      p_quiz_name: typeof body.name === "string" ? body.name.slice(0, 32) : "Random",
    });
    if (insertError) {
      console.error("Could not create quiz attempt", insertError.message);
      return jsonResponse({ error: "Could not start quiz. Please try again." }, 500);
    }

    const safeQuestions = storedQuestions.map((question: Record<string, unknown>) => ({
      type: encodeBase64(String(question.type)),
      difficulty: encodeBase64(String(question.difficulty)),
      category: encodeBase64(String(question.category)),
      question: encodeBase64(String(question.question)),
      answers: (question.answers as string[]).map(encodeBase64),
    }));

    return jsonResponse({ attempt_id: attemptId, results: safeQuestions });
  } catch (error) {
    console.error("start-quiz failed", error);
    return jsonResponse({ error: "Unable to start quiz" }, 500);
  }
});