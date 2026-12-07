import { serve } from "https://deno.land/std@0.168.0/http/server.ts";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

// Exact same key as Flutter app
const KEY = new TextEncoder().encode("my32lengthsupersecretnooneknows1");

async function decryptMessage(encrypted: string): Promise<string | null> {
  try {
    if (!encrypted || !encrypted.includes(":")) return null;
    const colonIdx = encrypted.indexOf(":");
    const ivB64 = encrypted.slice(0, colonIdx);
    const ctB64 = encrypted.slice(colonIdx + 1);
    
    const iv = Uint8Array.from(atob(ivB64), c => c.charCodeAt(0));
    const ct = Uint8Array.from(atob(ctB64), c => c.charCodeAt(0));
    
    const cryptoKey = await crypto.subtle.importKey(
      "raw", KEY, { name: "AES-CBC" }, false, ["decrypt"]
    );
    
    const pt = await crypto.subtle.decrypt({ name: "AES-CBC", iv }, cryptoKey, ct);
    return new TextDecoder().decode(pt);
  } catch {
    return null;
  }
}

serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  
  try {
    const { messages } = await req.json();
    const results: Record<string, string | null> = {};
    
    for (const [id, ciphertext] of Object.entries(messages as Record<string, string>)) {
      results[id] = await decryptMessage(ciphertext);
    }
    
    return new Response(JSON.stringify({ results }), {
      headers: { ...corsHeaders, "Content-Type": "application/json" }
    });
  } catch (err) {
    return new Response(JSON.stringify({ error: err.message }), {
      status: 500, headers: { ...corsHeaders, "Content-Type": "application/json" }
    });
  }
});
