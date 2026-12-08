// Sends emails with nodemailer.
//
// Configure in .env (Gmail "app password", Mailtrap, Brevo, …):
//   SMTP_HOST=smtp.gmail.com   SMTP_PORT=465   SMTP_USER=...   SMTP_PASS=...
//   MAIL_FROM="JobMatch AI <no-reply@jobmatch.ma>"
//
// Without SMTP settings (development), the email is printed in the backend
// console instead of being sent, so the reset flow can still be tested.
const nodemailer = require('nodemailer');

let transporter = null;

function getTransporter() {
  if (!process.env.SMTP_HOST) return null;
  if (!transporter) {
    const port = Number(process.env.SMTP_PORT) || 587;
    transporter = nodemailer.createTransport({
      host: process.env.SMTP_HOST,
      port,
      secure: port === 465,
      auth: process.env.SMTP_USER
        ? { user: process.env.SMTP_USER, pass: process.env.SMTP_PASS }
        : undefined,
    });
  }
  return transporter;
}

/** Returns true if the email was sent (or printed in dev). Never throws. */
async function sendMail({ to, subject, text }) {
  const t = getTransporter();
  if (!t) {
    console.log(`\n[mail] (no SMTP configured) To: ${to}\nSubject: ${subject}\n${text}\n`);
    return true;
  }
  try {
    await t.sendMail({
      from: process.env.MAIL_FROM || process.env.SMTP_USER,
      to,
      subject,
      text,
    });
    return true;
  } catch (error) {
    console.error('[mail] send failed:', error.message);
    return false;
  }
}

module.exports = { sendMail };
