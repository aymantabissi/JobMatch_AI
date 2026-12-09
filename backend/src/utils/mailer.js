// Sends emails. The provider is chosen from the environment variables:
//
// 1. BREVO_API_KEY   -> Brevo HTTPS API   (works on Railway Free/Hobby)
// 2. RESEND_API_KEY  -> Resend HTTPS API  (works on Railway Free/Hobby,
//                                          needs a verified domain)
// 3. SMTP_HOST       -> SMTP (nodemailer) (local / servers that allow SMTP.
//                                          Railway blocks SMTP below Pro)
// 4. nothing         -> the email is printed in the console (development)
//
// MAIL_FROM="JobMatch AI <you@example.com>" : sender (must be verified at the
// provider: Brevo "Senders", Resend "Domains", or your SMTP account).
const nodemailer = require('nodemailer');

const TIMEOUT_MS = 15000;

/** "JobMatch AI <a@b.com>" -> { name: 'JobMatch AI', email: 'a@b.com' } */
function parseFrom(value = '') {
  const match = value.match(/^\s*"?([^"<]*?)"?\s*<([^>]+)>\s*$/);
  if (match) return { name: match[1].trim() || 'JobMatch AI', email: match[2].trim() };
  return { name: 'JobMatch AI', email: value.trim() };
}

function provider() {
  if (process.env.BREVO_API_KEY) return 'brevo';
  if (process.env.RESEND_API_KEY) return 'resend';
  if (process.env.SMTP_HOST) return 'smtp';
  return 'console';
}

async function postJson(url, headers, body) {
  const response = await fetch(url, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json', Accept: 'application/json', ...headers },
    body: JSON.stringify(body),
    signal: AbortSignal.timeout(TIMEOUT_MS),
  });
  if (!response.ok) {
    const detail = await response.text().catch(() => '');
    throw new Error(`HTTP ${response.status} ${detail.slice(0, 300)}`);
  }
}

const senders = {
  // https://developers.brevo.com/reference/sendtransacemail
  brevo: ({ to, subject, text }, from) =>
    postJson(
      process.env.BREVO_API_URL || 'https://api.brevo.com/v3/smtp/email',
      { 'api-key': process.env.BREVO_API_KEY },
      {
        sender: { name: from.name, email: from.email },
        to: [{ email: to }],
        subject,
        textContent: text,
        htmlContent: `<pre style="font-family:inherit;white-space:pre-wrap">${escapeHtml(text)}</pre>`,
      }
    ),

  // https://resend.com/docs/api-reference/emails/send-email
  resend: ({ to, subject, text }, from) =>
    postJson(
      process.env.RESEND_API_URL || 'https://api.resend.com/emails',
      { Authorization: `Bearer ${process.env.RESEND_API_KEY}` },
      { from: `${from.name} <${from.email}>`, to: [to], subject, text }
    ),

  smtp: async ({ to, subject, text }, from) => {
    const port = Number(process.env.SMTP_PORT) || 587;
    const transporter = nodemailer.createTransport({
      host: process.env.SMTP_HOST,
      port,
      secure: port === 465,
      auth: process.env.SMTP_USER
        ? { user: process.env.SMTP_USER, pass: process.env.SMTP_PASS }
        : undefined,
    });
    await transporter.sendMail({ from: `${from.name} <${from.email}>`, to, subject, text });
  },
};

function escapeHtml(text) {
  return String(text).replace(/[&<>"']/g, (c) => ({
    '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;',
  })[c]);
}

/** Returns true if the email was sent (or printed in dev). Never throws. */
async function sendMail({ to, subject, text }) {
  const name = provider();

  if (name === 'console') {
    console.log(`\n[mail] (no email provider configured) To: ${to}\nSubject: ${subject}\n${text}\n`);
    return true;
  }

  const from = parseFrom(process.env.MAIL_FROM || process.env.SMTP_USER || '');
  if (!from.email) {
    console.error('[mail] MAIL_FROM is missing: email not sent');
    return false;
  }

  try {
    await senders[name]({ to, subject, text }, from);
    console.log(`[mail] sent with ${name} to ${to}`);
    return true;
  } catch (error) {
    console.error(`[mail] ${name} failed:`, error.message);
    return false;
  }
}

module.exports = { sendMail, parseFrom };
