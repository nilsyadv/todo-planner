import { ApiError } from './errors.js';

const EMAIL_RE = /^[^\s@]{1,64}@[^\s@]{1,190}\.[^\s@]{2,24}$/;
const TEMP_RE = /^[A-Za-z0-9]{8,32}$/;

/**
 * Validates the app's "send a temporary password" request. The mail text is a
 * fixed template: the caller can only choose the address and the password, so
 * this endpoint cannot be used to send arbitrary messages.
 */
export function parseResetMailRequest(rawBody) {
  let body;
  try {
    body = JSON.parse(rawBody);
  } catch {
    throw new ApiError(400, 'bad_request', 'Body must be JSON.');
  }
  if (body === null || typeof body !== 'object' || Array.isArray(body)) {
    throw new ApiError(400, 'bad_request', 'Body must be a JSON object.');
  }
  const email = typeof body.email === 'string' ? body.email.trim() : '';
  if (!EMAIL_RE.test(email)) {
    throw new ApiError(400, 'bad_request', 'email must be a valid address.');
  }
  const tempPassword = typeof body.tempPassword === 'string' ? body.tempPassword : '';
  if (!TEMP_RE.test(tempPassword)) {
    throw new ApiError(
      400,
      'bad_request',
      'tempPassword must be 8 to 32 letters or digits.',
    );
  }
  const minutes = Number.isInteger(body.validMinutes) ? body.validMinutes : 30;
  return {
    email: email.toLowerCase(),
    tempPassword,
    validMinutes: Math.min(Math.max(minutes, 5), 120),
  };
}

/** The message: plain text and a small HTML version. */
export function buildResetMail({ tempPassword, validMinutes }, appName) {
  const subject = `${appName}: your temporary password`;
  const text =
    `Hello,\n\n` +
    `Someone (hopefully you) asked to reset the password of your ${appName} account.\n\n` +
    `Your temporary password: ${tempPassword}\n\n` +
    `It works for ${validMinutes} minutes. Log in with it, and the app will ask you ` +
    `to choose a new password straight away.\n\n` +
    `If you did not ask for this, ignore this email: your current password still works.\n`;
  const html =
    `<p>Hello,</p>` +
    `<p>Someone (hopefully you) asked to reset the password of your <b>${appName}</b> account.</p>` +
    `<p>Your temporary password:</p>` +
    `<p style="font-size:22px;font-family:monospace;letter-spacing:2px"><b>${tempPassword}</b></p>` +
    `<p>It works for ${validMinutes} minutes. Log in with it, and the app will ask you to choose a new password straight away.</p>` +
    `<p style="color:#666">If you did not ask for this, ignore this email: your current password still works.</p>`;
  return { subject, text, html };
}

/**
 * Sends through a transactional-email HTTP API with the Resend request shape
 * (POST { from, to, subject, text, html } with a Bearer key). Brevo, Mailgun
 * and others offer compatible endpoints; point MAIL_API_URL at one.
 */
export async function sendResetMail(request, mail, fetchImpl = fetch) {
  const { subject, text, html } = buildResetMail(request, mail.appName);
  let res;
  try {
    res = await fetchImpl(mail.url, {
      method: 'POST',
      headers: {
        authorization: `Bearer ${mail.apiKey}`,
        'content-type': 'application/json',
      },
      body: JSON.stringify({
        from: mail.from,
        to: [request.email],
        subject,
        text,
        html,
      }),
      signal: AbortSignal.timeout(mail.timeoutMs ?? 15_000),
    });
  } catch {
    throw new ApiError(502, 'mail_failed', 'The mail service could not be reached.');
  }
  if (!res.ok) {
    // The provider's reply is not forwarded: it can echo the address.
    throw new ApiError(502, 'mail_failed', `The mail service refused the message (${res.status}).`);
  }
}
