import { findParticipant, registerParticipant, saveResponse } from "./db";
import { type Answers, banner, escapeHtml, field, message, page, textField } from "./html";
import { parseForm } from "./parse";
import { questionnaires } from "./schema";
import { verifyTurnstile } from "./turnstile";

interface Env {
  DB: D1Database;
  TURNSTILE_SITE_KEY: string;
  TURNSTILE_SECRET: string;
}

const TURNSTILE_SCRIPT = '<script src="https://challenges.cloudflare.com/turnstile/v0/api.js" async defer></script>';

const form = (action: string, fields: string, extra = "", error?: string) =>
  `${banner(error)}<form method="post" action="${action}">${fields}${extra}<button type="submit">Submit</button></form>`;

const questionFields = (name: string, answers: Answers) => questionnaires[name].items.map((i) => field(i, answers)).join("");

function intakePage(env: Env, answers: Answers, error?: string, status = 200) {
  const fields =
    textField("firstName", "First name", answers) + textField("lastName", "Last name", answers) +
    textField("email", "Email", answers, "email") + textField("phone", "Phone number", answers, "tel", false) +
    questionFields("intake", answers);
  const widget = `<div class="cf-turnstile" data-sitekey="${escapeHtml(env.TURNSTILE_SITE_KEY)}"></div>`;
  return page("Study intake", form("/intake", fields, widget, error), TURNSTILE_SCRIPT, status);
}

async function intake(request: Request, env: Env): Promise<Response> {
  if (request.method === "GET") return intakePage(env, null);

  const data = await request.formData();
  const human = await verifyTurnstile(env.TURNSTILE_SECRET, data.get("cf-turnstile-response") as string | null,
    request.headers.get("CF-Connecting-IP"));
  if (!human) return intakePage(env, data, "Verification failed. Please try again.", 403);

  const values = parseForm(questionnaires.intake.items, data);
  if (values instanceof Error) return intakePage(env, data, values.message, 400);

  const text = (k: string) => String(data.get(k) ?? "").trim();
  const who = { firstName: text("firstName"), lastName: text("lastName"), email: text("email").toLowerCase(), phone: text("phone") || null };
  if (!who.firstName || !who.lastName || !who.email.includes("@")) {
    return intakePage(env, data, "Name and a valid email are required.", 400);
  }
  const created = await registerParticipant(env.DB, questionnaires.intake, values, who);
  return created
    ? message("Thank you", "You are registered. You will receive survey links by email.")
    : message("Already registered", "This email address is already registered.");
}

async function survey(request: Request, env: Env, token: string, name: "soundbath" | "final", session?: number): Promise<Response> {
  const participant = await findParticipant(env.DB, token);
  if (!participant?.cohort) return message("Not found", "This link is not valid.", 404);

  const q = questionnaires[name];
  const action = new URL(request.url).pathname;
  const title = name === "final" ? "Final questionnaire" : `Soundbath ${session} survey`;
  if (request.method === "GET") return page(title, form(action, questionFields(name, null)));

  const data = await request.formData();
  const values = parseForm(q.items, data);
  if (values instanceof Error) return page(title, form(action, questionFields(name, data), "", values.message), "", 400);
  const saved = await saveResponse(env.DB, name, q, values, token, session);
  return message("Thank you", saved ? "Your response was recorded." : "Your response was already recorded.");
}

export default {
  async fetch(request: Request, env: Env): Promise<Response> {
    const { pathname } = new URL(request.url);
    if (request.method !== "GET" && request.method !== "POST") return message("Method not allowed", "", 405);

    if (pathname === "/intake") return intake(request, env);

    const sb = pathname.match(/^\/p\/([0-9a-f]{64})\/soundbath\/(\d+)$/);
    if (sb) {
      const session = Number(sb[2]);
      if (session < 1 || session > questionnaires.soundbath.perSession!) return message("Not found", "", 404);
      return survey(request, env, sb[1], "soundbath", session);
    }
    const fin = pathname.match(/^\/p\/([0-9a-f]{64})\/final$/);
    if (fin) return survey(request, env, fin[1], "final");

    return message("Not found", "", 404);
  },
};
