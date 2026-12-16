const KEY = 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InhzcHZsZGVhbGtjbXh4bXNvbWlsIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NzQ5MzY4OTgsImV4cCI6MjA5MDUxMjg5OH0.SJO2QyY8AEsCRG2Lt1IRMB6F-TOcXLyOVI1pHs1N9ZM';
const BASE = 'https://xspvldealkcmxxmsomil.supabase.co/rest/v1';
async function q(path, label) {
  try {
    const r = await fetch(BASE + path, { headers: { apikey: KEY, Authorization: 'Bearer ' + KEY } });
    const body = await r.text();
    console.log(label, r.status, body.slice(0, 300));
  } catch (e) { console.log(label, 'FETCH_ERROR', e.message); }
}
(async () => {
  await q('/ads?select=id,title,is_active,start_date,end_date&is_active=eq.true&limit=5', 'ADS_ACTIVE');
  await q('/messages?select=id,conversation_id,sender_id,receiver_id,is_seen,timestamp&order=timestamp.desc&limit=3', 'MESSAGES_TS');
  await q('/messages?select=id&created_at=gt.1970-01-01&limit=1', 'MESSAGES_CREATED_AT(expect 400)');
  await q('/follows?select=follower_id,following_id&limit=5', 'FOLLOWS');
})();
