// Kyméa : prévient le destinataire quand une bouteille ou un oiseau arrive. L'expéditeur n'en sait rien.
import webpush from 'npm:web-push@3.6.7';
import { createClient } from 'npm:@supabase/supabase-js@2';

Deno.serve(async req => {
  if (req.headers.get('x-cron') !== Deno.env.get('CRON_SECRET')) return new Response('non', { status: 401 });
  webpush.setVapidDetails('https://kymea.app', Deno.env.get('VAPID_PUBLIC')!, Deno.env.get('VAPID_PRIVATE')!);
  const db = createClient(Deno.env.get('SUPABASE_URL')!, Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!);
  // on marque d'abord : une bouteille n'est jamais annoncée deux fois
  const { data: landed, error } = await db.from('bottles').update({ notified_at: new Date().toISOString() })
    .is('notified_at', null).lte('arrives_at', new Date().toISOString()).select('recipient, kind');
  if (error) return new Response(error.message, { status: 500 });
  let sent = 0;
  for (const b of landed ?? []) {
    const { data: phones } = await db.from('push_subs').select('endpoint, sub').eq('user_id', b.recipient);
    const body = b.kind === 'oiseau' ? "Un oiseau s'est posé sur ton île." : "Une bouteille vient d'arriver à ta crique.";
    for (const p of phones ?? []) {
      try { await webpush.sendNotification(p.sub, JSON.stringify({ title: 'Kyméa', body })); sent++; }
      catch (e) { if ([404, 410].includes((e as { statusCode?: number }).statusCode!)) await db.from('push_subs').delete().eq('endpoint', p.endpoint); }
    }
  }
  return new Response(JSON.stringify({ sent }), { headers: { 'Content-Type': 'application/json' } });
});
