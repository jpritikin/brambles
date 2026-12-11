import type { Item } from "./schema";

export type Value = string | number | null;

function parseItem(item: Item, raw: unknown): Value | Error {
  const text = typeof raw === "string" ? raw.trim() : "";
  if (text === "") return item.optional ? null : new Error(`"${item.label}" is required`);
  switch (item.type) {
    case "boolean":
      return text === "1" || text === "0" ? Number(text) : new Error(`Invalid answer for "${item.label}"`);
    case "choice":
      return item.levels!.includes(text) ? text : new Error(`Invalid answer for "${item.label}"`);
    case "text":
      return text;
    default: {
      const n = Number(text);
      const ok = Number.isFinite(n) && (item.type === "number" || Number.isInteger(n)) &&
        (item.min === undefined || n >= item.min) && (item.max === undefined || n <= item.max);
      return ok ? n : new Error(`Invalid number for "${item.label}"`);
    }
  }
}

export function parseForm(items: Item[], form: FormData): Record<string, Value> | Error {
  const values: Record<string, Value> = {};
  for (const item of items) {
    const v = parseItem(item, form.get(item.name));
    if (v instanceof Error) return v;
    values[item.name] = v;
  }
  return values;
}
