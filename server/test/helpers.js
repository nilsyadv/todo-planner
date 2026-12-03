import { createServer } from 'node:http';

import { createApp } from '../src/app.js';

export const KEY = 'sk-test-0123456789abcdef';

export const PLAN = {
  summary: 'A short plan',
  tasks: [
    { title: 'Draft outline', date: '2026-11-25', time: '09:00', priority: 'high' },
    { title: 'Review', date: '2026-11-26' },
  ],
};

/** A fake AI provider. Queue responders per provider; default = success. */
export async function startMock() {
  const requests = [];
  const queue = { anthropic: [], openai: [], gemini: [] };

  const anthropicOk = (text = JSON.stringify(PLAN), extra = {}) => ({
    status: 200,
    json: {
      id: 'msg_1',
      type: 'message',
      role: 'assistant',
      model: 'm',
      content: [{ type: 'text', text }],
      stop_reason: 'end_turn',
      stop_sequence: null,
      usage: { input_tokens: 1, output_tokens: 1 },
      ...extra,
    },
  });
  const openaiOk = (content = JSON.stringify(PLAN), choice = {}) => ({
    status: 200,
    json: { choices: [{ message: { role: 'assistant', content }, finish_reason: 'stop', ...choice }] },
  });
  const geminiOk = (text = JSON.stringify(PLAN), candidate = {}) => ({
    status: 200,
    json: { candidates: [{ content: { parts: [{ text }] }, finishReason: 'STOP', ...candidate }] },
  });

  const server = createServer(async (req, res) => {
    const chunks = [];
    for await (const c of req) chunks.push(c);
    const text = Buffer.concat(chunks).toString('utf8');
    const rec = {
      method: req.method,
      path: req.url,
      headers: req.headers,
      body: text ? JSON.parse(text) : undefined,
    };
    requests.push(rec);

    const provider = req.url.startsWith('/v1/messages')
      ? 'anthropic'
      : req.url.startsWith('/v1/chat/completions')
        ? 'openai'
        : 'gemini';
    const responder = queue[provider].shift();
    const out =
      (responder ? responder(rec) : undefined) ??
      { anthropic: anthropicOk, openai: openaiOk, gemini: geminiOk }[provider]();

    if (out.hang) return; // never answer
    res.writeHead(out.status, { 'content-type': 'application/json' });
    res.end(JSON.stringify(out.json));
  });

  await new Promise((r) => server.listen(0, '127.0.0.1', r));
  const url = `http://127.0.0.1:${server.address().port}`;

  return {
    url,
    requests,
    queue,
    ok: { anthropic: anthropicOk, openai: openaiOk, gemini: geminiOk },
    close: () =>
      new Promise((r) => {
        server.closeAllConnections();
        server.close(r);
      }),
  };
}

/** The proxy under test, listening on an ephemeral port. */
export async function startProxy(mockUrl, overrides = {}) {
  const logs = [];
  const { handler, config } = createApp({
    urls: { anthropic: mockUrl, openai: mockUrl, gemini: mockUrl },
    log: (line) => logs.push(line),
    upstreamTimeoutMs: 5000,
    ...overrides,
  });
  const server = createServer(handler);
  await new Promise((r) => server.listen(0, '127.0.0.1', r));
  const url = `http://127.0.0.1:${server.address().port}`;

  return {
    url,
    logs,
    config,
    close: () =>
      new Promise((r) => {
        server.closeAllConnections();
        server.close(r);
      }),
  };
}

export const validBody = (over = {}) => ({
  provider: 'anthropic',
  model: 'claude-opus-5-5',
  text: 'Plan my week to prepare for an exam',
  today: '2026-11-24',
  timezone: 'Asia/Kolkata',
  categories: ['Work', 'Study'],
  ...over,
});

export async function post(proxyUrl, body, { headers = {}, key = KEY, raw } = {}) {
  const res = await fetch(`${proxyUrl}/v1/plan`, {
    method: 'POST',
    headers: {
      'content-type': 'application/json',
      ...(key ? { 'x-provider-key': key } : {}),
      ...headers,
    },
    body: raw ?? JSON.stringify(body),
  });
  const text = await res.text();
  let json;
  try {
    json = JSON.parse(text);
  } catch {
    // not JSON
  }
  return { status: res.status, json, text, headers: res.headers };
}
