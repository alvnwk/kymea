-- Kyméa : appelle la fonction « notify » chaque minute. Remplacez COLLEZ_CRON_SECRET par votre CRON_SECRET, puis « Run ».
create extension if not exists pg_cron;
create extension if not exists pg_net;
select cron.schedule('kymea-notify', '* * * * *', $$
  select net.http_post(
    url := 'https://lzankpmklgoxiqjtpruz.supabase.co/functions/v1/notify',
    headers := '{"Content-Type": "application/json", "x-cron": "COLLEZ_CRON_SECRET"}'::jsonb
  );
$$);
