import { createHandler } from "./service.mjs";

const needed = (key: string) => {
  const value = Deno.env.get(key);
  if (!value) throw new Error(`Missing server configuration: ${key}`);
  return value;
};
const endpoint = needed("SUPABASE_URL").replace(/\/$/, "");
const key = Deno.env.get("SUPABASE_PUBLISHABLE_KEY") ?? needed("SUPABASE_ANON_KEY");
const serviceKey = Deno.env.get("KROVOVI_BACKEND_KEY") ?? needed("SUPABASE_SERVICE_ROLE_KEY");
const verifier = needed("KROVOVI_VERIFIER_URL");
if (!verifier.startsWith("https://") && !/^http:\/\/(127\.0\.0\.1|localhost|host\.docker\.internal):[0-9]+\//.test(verifier)) {
  throw new Error("Use HTTPS for a non-local verifier.");
}
const verifierSecret = needed("KROVOVI_VERIFIER_SECRET");
if (verifierSecret.length < 32) throw new Error("Verifier secret must have at least 32 characters.");
const serviceHeaders: Record<string, string> = { apikey: serviceKey, "Content-Type": "application/json" };
if (serviceKey.split(".").length === 3) serviceHeaders.Authorization = "Bearer " + serviceKey;

Deno.serve(createHandler({
  origins: (Deno.env.get("KROVOVI_WEB_ORIGINS") ?? "http://localhost:8080").split(",").map(s => s.trim()),
  authenticate: async (token: string) => {
    const r = await fetch(endpoint + "/auth/v1/user", {
      headers: { apikey: key, Authorization: "Bearer " + token },
      signal: AbortSignal.timeout(4000),
    });
    return r.ok ? (await r.json()).id : null;
  },
  rpc: async (name: string, args: unknown) => {
    const r = await fetch(endpoint + "/rest/v1/rpc/" + name, {
      method: "POST", headers: serviceHeaders, body: JSON.stringify(args), signal: AbortSignal.timeout(4500),
    });
    if (!r.ok) throw new Error("Database call failed");
    return r.json();
  },
  verify: async (payload: unknown) => {
    const r = await fetch(verifier, {
      method: "POST", headers: { Authorization: "Bearer " + verifierSecret, "Content-Type": "application/json" },
      body: JSON.stringify(payload), signal: AbortSignal.timeout(7000),
    });
    if (!r.ok) throw new Error("Verifier unavailable");
    return r.json();
  },
}));
