import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type, x-cron-secret'
};

function buildReminderEmailHtml(name: string, streak: number, appUrl: string) {
  const safeName = (name || 'Learner').replace(/[<>&"]/g, '');
  const headline = streak > 0
    ? `Keep your ${streak}-day streak alive!`
    : `Play today to start your streak!`;
  const sub = streak > 0
    ? `You haven't played Wordly Learn today yet. Solve one quick word before midnight to protect your ${streak}-day streak.`
    : `A fresh daily word is waiting for you on Wordly Learn. Play one quick round to start building your streak!`;

  return `
    <div style="font-family:Inter,Segoe UI,Arial,sans-serif;max-width:520px;margin:0 auto;padding:24px;background:#f6f7fb;border-radius:16px;">
      <div style="background:#ffffff;border:1px solid #e2e8f0;border-radius:14px;padding:24px;text-align:center;">
        <div style="font-size:13px;font-weight:800;letter-spacing:0.08em;text-transform:uppercase;color:#4f46e5;margin-bottom:8px;">
          Wordly Learn
        </div>
        <h1 style="margin:0 0 10px;font-size:22px;color:#111827;">${headline}</h1>
        <p style="margin:0 0 20px;font-size:14px;line-height:1.55;color:#475569;">
          Hi ${safeName},<br/>${sub}
        </p>
        <a href="${appUrl}" style="display:inline-block;padding:12px 24px;border-radius:10px;background:#4f46e5;color:#ffffff;font-weight:800;font-size:14px;text-decoration:none;">
          Play Wordly Now
        </a>
        <p style="margin:20px 0 0;font-size:11.5px;color:#94a3b8;">
          You can turn off daily email reminders anytime in Profile &amp; Preferences.
        </p>
      </div>
    </div>
  `;
}

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders });
  }

  try {
    const cronSecret = Deno.env.get('CRON_SECRET') || '';
    if (cronSecret && req.headers.get('x-cron-secret') !== cronSecret) {
      return new Response(JSON.stringify({ error: 'Unauthorized' }), {
        status: 401,
        headers: { ...corsHeaders, 'Content-Type': 'application/json' }
      });
    }

    const supabaseUrl = Deno.env.get('SUPABASE_URL')!;
    const serviceRoleKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!;
    const resendApiKey = Deno.env.get('RESEND_API_KEY') || '';
    const fromEmail = Deno.env.get('REMINDER_FROM_EMAIL') || 'Wordly Learn <onboarding@resend.dev>';
    const appUrl = Deno.env.get('APP_URL') || 'https://wordly-learn.vercel.app';

    if (!resendApiKey) {
      return new Response(JSON.stringify({
        error: 'RESEND_API_KEY secret is not configured in Supabase Edge Function Secrets.'
      }), {
        status: 500,
        headers: { ...corsHeaders, 'Content-Type': 'application/json' }
      });
    }

    const supabase = createClient(supabaseUrl, serviceRoleKey);
    const today = new Date().toISOString().slice(0, 10);

    const { data: settingsRows, error: sErr } = await supabase
      .from('user_settings')
      .select('user_id, email_reminders, last_reminder_sent_date')
      .eq('email_reminders', true);

    if (sErr) throw sErr;

    let sent = 0;
    let skipped = 0;
    let failed = 0;

    for (const row of settingsRows || []) {
      if (row.last_reminder_sent_date === today) {
        skipped++;
        continue;
      }

      const [profRes, statsRes] = await Promise.all([
        supabase.from('profiles').select('name, email').eq('id', row.user_id).maybeSingle(),
        supabase.from('user_stats').select('daily_streak, last_won_date').eq('user_id', row.user_id).maybeSingle()
      ]);

      const email = profRes.data?.email;
      const name = profRes.data?.name || 'Learner';
      const lastWonDate = statsRes.data?.last_won_date;
      const streak = statsRes.data?.daily_streak || 0;

      if (!email || lastWonDate === today) {
        skipped++;
        continue;
      }

      const subject = streak > 0
        ? `🔥 Save your ${streak}-day Wordly streak today!`
        : `Play today's Wordly word and start your streak!`;

      const mailRes = await fetch('https://api.resend.com/emails', {
        method: 'POST',
        headers: {
          'Authorization': `Bearer ${resendApiKey}`,
          'Content-Type': 'application/json'
        },
        body: JSON.stringify({
          from: fromEmail,
          to: [email],
          subject,
          html: buildReminderEmailHtml(name, streak, appUrl)
        })
      });

      if (mailRes.ok) {
        await supabase
          .from('user_settings')
          .update({ last_reminder_sent_date: today, updated_at: new Date().toISOString() })
          .eq('user_id', row.user_id);
        sent++;
      } else {
        failed++;
      }
    }

    return new Response(JSON.stringify({ ok: true, today, sent, skipped, failed }), {
      headers: { ...corsHeaders, 'Content-Type': 'application/json' }
    });
  } catch (err) {
    return new Response(JSON.stringify({ error: String(err) }), {
      status: 500,
      headers: { ...corsHeaders, 'Content-Type': 'application/json' }
    });
  }
});
