export async function verifyTurnstile(secret: string, response: string | null, ip: string | null): Promise<boolean> {
  if (!response) return false;
  const body = new FormData();
  body.set("secret", secret);
  body.set("response", response);
  if (ip) body.set("remoteip", ip);
  const res = await fetch("https://challenges.cloudflare.com/turnstile/v0/siteverify", { method: "POST", body });
  return ((await res.json()) as { success: boolean }).success;
}
