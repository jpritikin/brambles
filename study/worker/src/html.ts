import type { Item } from "./schema";

export const escapeHtml = (s: string) =>
  s.replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" })[c]!);

const label = (s: string) => escapeHtml(s).replace(/\*\*(.+?)\*\*/g, "<strong>$1</strong>");

export type Answers = FormData | null;

const answer = (answers: Answers, name: string) => escapeHtml(String(answers?.get(name) ?? ""));

const radios = (name: string, options: [string, string][], required: boolean, answers: Answers) =>
  options
    .map(([value, text], i) => {
      const checked = answers?.get(name) === value ? " checked" : "";
      return `<label class="opt"><input type="radio" name="${name}" value="${escapeHtml(value)}"${required && i === 0 ? " required" : ""}${checked}> ${escapeHtml(text)}</label>`;
    })
    .join("");

function control(item: Item, answers: Answers): string {
  const required = !item.optional;
  switch (item.type) {
    case "boolean": return radios(item.name, [["1", "Yes"], ["0", "No"]], required, answers);
    case "choice": return radios(item.name, item.levels!.map((l) => [l, l]), required, answers);
    case "text": return `<textarea name="${item.name}" rows="3">${answer(answers, item.name)}</textarea>`;
    default: {
      const attrs = [item.min !== undefined && `min="${item.min}"`, item.max !== undefined && `max="${item.max}"`]
        .filter(Boolean).join(" ");
      return `<input type="number" name="${item.name}" value="${answer(answers, item.name)}" ${item.type === "number" ? 'step="any"' : ""} ${attrs} ${required ? "required" : ""}>`;
    }
  }
}

const fieldset = (legend: string, input: string) =>
  `<fieldset><legend>${legend}</legend>${input}<div class="error" aria-live="polite"></div></fieldset>`;

export const field = (item: Item, answers: Answers) =>
  fieldset(label(item.label) + (item.optional ? " <em>(optional)</em>" : ""), control(item, answers));

export const textField = (name: string, text: string, answers: Answers, type = "text", required = true) =>
  fieldset(escapeHtml(text) + (required ? "" : " <em>(optional)</em>"),
    `<input type="${type}" name="${name}" value="${answer(answers, name)}"${required ? " required" : ""}>`);

const VALIDATION_SCRIPT = `<script>
for (const form of document.forms) {
  form.noValidate = true;
  const show = (fs) => {
    const input = fs.querySelector("input,textarea");
    fs.querySelector(".error").textContent = input.validity.valid ? "" : input.validationMessage;
    return input.validity.valid;
  };
  for (const fs of form.querySelectorAll("fieldset")) {
    if (!fs.querySelector("input,textarea")) continue;
    fs.addEventListener("change", () => show(fs));
    fs.addEventListener("focusout", () => show(fs));
  }
  form.addEventListener("submit", (e) => {
    const invalid = [...form.querySelectorAll("fieldset")].filter((fs) => fs.querySelector("input,textarea") && !show(fs));
    if (invalid.length) { e.preventDefault(); invalid[0].scrollIntoView({ block: "center" }); }
  });
}
</script>`;

export function page(title: string, body: string, head = "", status = 200): Response {
  const html = `<!DOCTYPE html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>${escapeHtml(title)}</title>${head}
<style>body{font:16px/1.5 system-ui,sans-serif;max-width:40rem;margin:2rem auto;padding:0 1rem}
fieldset{border:0;border-top:1px solid #ccc;margin:1rem 0;padding:.5rem 0}legend{font-weight:600}
.opt{display:block}input[type=text],input[type=email],input[type=tel],input[type=number],textarea{width:100%;box-sizing:border-box}
.error{color:#b00020}.banner{border:1px solid #b00020;padding:.5rem 1rem;color:#b00020}</style></head><body><h1>${escapeHtml(title)}</h1>${body}${VALIDATION_SCRIPT}</body></html>`;
  return new Response(html, { status, headers: { "content-type": "text/html; charset=utf-8" } });
}

export const message = (title: string, text: string, status = 200) =>
  page(title, `<p>${escapeHtml(text)}</p>`, "", status);

export const banner = (error?: string) =>
  error ? `<p class="banner" role="alert">${escapeHtml(error.replaceAll("**", ""))}</p>` : "";
