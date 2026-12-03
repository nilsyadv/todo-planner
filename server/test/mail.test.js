import assert from 'node:assert/strict';
import { createServer } from 'node:http';
import { after, before, beforeEach, describe, test } from 'node:test';

import { buildResetMail, parseResetMailRequest } from '../src/mail.js';
import { startProxy } from './helpers.js';

let mailApi; // a fake transactional-email provider
const sent = [];
let reply = { status: 200, body: { id: 'x' } };
let proxy;
let open; // proxy without mail configured

const mailBody = (over = {}) => ({
  email: 'Olivia@Example.com',
  tempPassword: 'Ab3dEf6hJk',
  ...over,
});
const send = (url, body, headers = {}) =>
  fetch(`${url}/v1/mail/reset`, {
    method: 'POST',
    headers: { 'content-type': 'application/json', ...headers },
    body: typeof body === 'string' ? body : JSON.stringify(body),
  });

before(async () => {
  mailApi = createServer(async (req, res) => {
    const chunks = [];
    for await (const c of req) chunks.push(c);
    sent.push({
      headers: req.headers,
      body: JSON.parse(Buffer.concat(chunks).toString('utf8')),
    });
    res.writeHead(reply.status, { 'content-type': 'application/json' });
    res.end(JSON.stringify(reply.body));
  });
  await new Promise((r) => mailApi.listen(0, '127.0.0.1', r));
  const mailUrl = `http://127.0.0.1:${mailApi.address().port}/emails`;

  proxy = await startProxy('http://unused', {
    accessToken: 'secret-token',
    mail: {
      apiKey: 'mail-key-123',
      from: 'TODO Planner <no-reply@example.com>',
      url: mailUrl,
      appName: 'TODO Planner',
    },
    resetMailPerIp: 50,
    resetMailPerAddress: 3,
  });
  open = await startProxy('http://unused');
});
after(async () => {
  await proxy.close();
  await open.close();
  mailApi.closeAllConnections();
  await new Promise((r) => mailApi.close(r));
});
beforeEach(() => {
  sent.length = 0;
  reply = { status: 200, body: { id: 'x' } };
});

describe('request validation', () => {
  test('accepts a good request and normalizes the address', () => {
    const r = parseResetMailRequest(JSON.stringify(mailBody()));
    assert.equal(r.email, 'olivia@example.com');
    assert.equal(r.validMinutes, 30);
  });

  test('rejects bad bodies', () => {
    const bad = (b) =>
      assert.throws(() => parseResetMailRequest(typeof b === 'string' ? b : JSON.stringify(b)), {
        code: 'bad_request',
      });
    bad('not json');
    bad([]);
    bad(mailBody({ email: 'nope' }));
    bad(mailBody({ email: 'a b@x.com' }));
    bad(mailBody({ tempPassword: 'short' }));
    bad(mailBody({ tempPassword: 'has space 12345' }));
    bad(mailBody({ tempPassword: 'x'.repeat(40) }));
  });

  test('validity is clamped', () => {
    assert.equal(parseResetMailRequest(JSON.stringify(mailBody({ validMinutes: 1 }))).validMinutes, 5);
    assert.equal(parseResetMailRequest(JSON.stringify(mailBody({ validMinutes: 9999 }))).validMinutes, 120);
  });
});

describe('the message', () => {
  test('is a fixed template with the password and the lifetime', () => {
    const m = buildResetMail({ tempPassword: 'Ab3dEf6hJk', validMinutes: 30 }, 'TODO Planner');
    assert.match(m.subject, /temporary password/);
    assert.match(m.text, /Ab3dEf6hJk/);
    assert.match(m.text, /30 minutes/);
    assert.match(m.html, /Ab3dEf6hJk/);
    assert.match(m.text, /ignore this email/);
  });
});

describe('POST /v1/mail/reset', () => {
  test('sends one email through the provider', async () => {
    const r = await send(proxy.url, mailBody(), { 'x-proxy-token': 'secret-token' });
    assert.equal(r.status, 200);
    assert.deepEqual(await r.json(), { sent: true });
    assert.equal(sent.length, 1);
    assert.equal(sent[0].headers.authorization, 'Bearer mail-key-123');
    assert.deepEqual(sent[0].body.to, ['olivia@example.com']);
    assert.equal(sent[0].body.from, 'TODO Planner <no-reply@example.com>');
    assert.match(sent[0].body.text, /Ab3dEf6hJk/);
  });

  test('needs the access token', async () => {
    const r = await send(proxy.url, mailBody());
    assert.equal(r.status, 401);
    assert.equal((await r.json()).error.code, 'proxy_token');
    assert.equal(sent.length, 0);
  });

  test('a server without mail settings says so (the app falls back)', async () => {
    const r = await send(open.url, mailBody());
    assert.equal(r.status, 503);
    assert.equal((await r.json()).error.code, 'mail_not_configured');
  });

  test('only POST', async () => {
    const r = await fetch(`${proxy.url}/v1/mail/reset`, {
      headers: { 'x-proxy-token': 'secret-token' },
    });
    assert.equal(r.status, 405);
  });

  test('a provider failure is a 502 that does not leak its reply', async () => {
    reply = { status: 422, body: { message: 'invalid to: olivia@example.com' } };
    const r = await send(proxy.url, mailBody(), { 'x-proxy-token': 'secret-token' });
    assert.equal(r.status, 502);
    const text = await r.text();
    assert.match(text, /mail_failed/);
    assert.doesNotMatch(text, /olivia@example.com/);
  });

  test('3 mails per address per hour', async () => {
    const h = { 'x-proxy-token': 'secret-token' };
    const body = mailBody({ email: 'limit@example.com' });
    for (let i = 0; i < 3; i++) assert.equal((await send(proxy.url, body, h)).status, 200);
    const r = await send(proxy.url, body, h);
    assert.equal(r.status, 429);
    assert.ok(r.headers.get('retry-after'));
    // Another address is unaffected.
    assert.equal(
      (await send(proxy.url, mailBody({ email: 'other@example.com' }), h)).status,
      200,
    );
  });

  test('logs never contain the address or the password', async () => {
    proxy.logs.length = 0;
    await send(proxy.url, mailBody({ email: 'private@example.com' }), {
      'x-proxy-token': 'secret-token',
    });
    const all = JSON.stringify(proxy.logs);
    assert.doesNotMatch(all, /private@example.com/);
    assert.doesNotMatch(all, /Ab3dEf6hJk/);
  });
});
