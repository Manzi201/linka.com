// ═══════════════════════════════════════════
// Linka — Supabase client (shared)
// Same credentials as Flutter app
// ═══════════════════════════════════════════
import { createClient } from 'https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2/+esm';

export const supabase = createClient(
  'https://xspvldealkcmxxmsomil.supabase.co',
  'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InhzcHZsZGVhbGtjbXh4bXNvbWlsIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NzQ5MzY4OTgsImV4cCI6MjA5MDUxMjg5OH0.SJO2QyY8AEsCRG2Lt1IRMB6F-TOcXLyOVI1pHs1N9ZM'
);

// ── Auth helpers ─────────────────────────────
export async function getCurrentUser() {
  const { data: { user } } = await supabase.auth.getUser();
  return user;
}

export async function getProfile(userId) {
  const { data } = await supabase
    .from('profiles')
    .select('*')
    .eq('id', userId)
    .single();
  return data;
}

export async function signOut() {
  await supabase.auth.signOut();
  window.location.href = '/login.html';
}

// ── Auth state listener ───────────────────────
export function onAuthChange(callback) {
  return supabase.auth.onAuthStateChange((_event, session) => {
    callback(session?.user ?? null);
  });
}
