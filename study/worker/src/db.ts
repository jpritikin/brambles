import type { Questionnaire } from "./schema";
import type { Value } from "./parse";

export const newToken = () =>
  [...crypto.getRandomValues(new Uint8Array(32))].map((b) => b.toString(16).padStart(2, "0")).join("");

export interface Identity {
  firstName: string;
  lastName: string;
  email: string;
  phone: string | null;
}

export async function findParticipant(db: D1Database, token: string) {
  return db.prepare("SELECT id, cohort FROM participants WHERE token = ?")
    .bind(token).first<{ id: number; cohort: number | null }>();
}

function insertResponse(db: D1Database, table: string, q: Questionnaire, values: Record<string, Value>, token: string, session?: number) {
  const names = q.items.map((i) => i.name);
  const keyCols = session === undefined ? [] : ["session"];
  const cols = ["participant_id", ...keyCols, ...names].join(", ");
  const marks = [...keyCols, ...names].map(() => "?").join(", ");
  return db.prepare(`INSERT OR IGNORE INTO ${table} (${cols}) SELECT id, ${marks} FROM participants WHERE token = ?`)
    .bind(...(session === undefined ? [] : [session]), ...names.map((n) => values[n]), token);
}

export async function saveResponse(db: D1Database, table: string, q: Questionnaire, values: Record<string, Value>, token: string, session?: number) {
  const result = await insertResponse(db, table, q, values, token, session).run();
  return result.meta.changes > 0;
}

export async function registerParticipant(db: D1Database, q: Questionnaire, values: Record<string, Value>, who: Identity) {
  const token = newToken();
  try {
    await db.batch([
      db.prepare("INSERT INTO participants (token) VALUES (?)").bind(token),
      db.prepare("INSERT INTO identities (participant_id, first_name, last_name, email, phone) SELECT id, ?, ?, ?, ? FROM participants WHERE token = ?")
        .bind(who.firstName, who.lastName, who.email, who.phone, token),
      insertResponse(db, "intake", q, values, token),
    ]);
    return true;
  } catch (e) {
    if (String(e).includes("identities.email")) return false;
    throw e;
  }
}
