import assert from 'node:assert/strict';
import { after, before, beforeEach, describe, test } from 'node:test';

import { KEY, PLAN, post, startMock, startProxy, validBody } from './helpers.js';

let mock;
let proxy;

before(async () => {
  mock = await startMock();
  proxy = await startProxy(mock.url, { rateLimitMax: 1000 });
});
after(async () => {
  await proxy.close();
  await mock.close();
});
beforeEach(() => {
  mock.requests.length = 0;
  for (const q of Object.values(mock.queue)) q.length = 0;
  proxy.logs.length = 0;
});

const code = (r) => r.json?.error?.code;

describe('routes', () => {
  test('healthz', async () => {
    const r = await fetch(`${proxy.url}/healthz`);
    assert.equal(r.status, 200);
    assert.deepEqual(await r.json(), { ok: true });
  });

  test('404 and 405', async () => {
    assert.equal((await fetch(`${proxy.url}/nope`)).status, 404);
    assert.equal((await fetch(`${proxy.url}/v1/plan`)).status, 405);
    assert.equal((await fetch(`${proxy.url}/healthz`, { method: 'POST' })).status, 405);
  });

  test('responses are not cacheable and sniff-proof', async () => {
    const r = await post(proxy.url, validBody());
    assert.equal(r.headers.get('cache-control'), 'no-store');
    assert.equal(r.headers.get('x-content-type-options'), 'nosniff');
  });
});

describe('Anthropic', () => {
  test('success: request shape and sanitized answer', async () => {
    const r = await post(proxy.url, validBody());

    assert.equal(r.status, 200);
    assert.equal(r.json.summary, 'A short plan');
    assert.deepEqual(r.json.tasks.map((t) => t.title), ['Draft outline', 'Review']);
    assert.equal(r.json.tasks[0].priority, 'high');
    assert.equal(r.json.tasks[1].priority, 'none');

    assert.equal(mock.requests.length, 1);
    const up = mock.requests[0];
    assert.equal(up.path, '/v1/messages');
    // Official SDK (1.13): the credential travels as a Bearer token.
    assert.equal(up.headers.authorization, `Bearer ${KEY}`);
    assert.ok(up.headers['anthropic-version']);
    assert.equal(up.body.model, 'claude-opus-5-5');
    assert.equal(up.body.max_tokens, 16000);
    assert.match(up.body.system, /Tuesday 2026-11-24/);
    assert.match(up.body.system, /"Work", "Study"/);
    assert.equal(up.body.messages[0].role, 'user');
    assert.equal(up.body.messages[0].content, `Goal:\n${validBody().text}`);
    assert.equal(up.body.output_config.format.type, 'json_schema');
    // Settings that current models reject or that the user's model may not know.
    for (const forbidden of ['tool_choice', 'tools', 'thinking', 'temperature', 'top_p', 'top_k']) {
      assert.equal(forbidden in up.body, false, forbidden);
    }
  });

  test('older model without structured outputs: retried without them', async () => {
    mock.queue.anthropic.push(() => ({
      status: 400,
      json: { type: 'error', error: { type: 'invalid_request_error', message: 'output_config.format is not supported for this model' } },
    }));
    const r = await post(proxy.url, validBody({ model: 'claude-old' }));
    assert.equal(r.status, 200);
    assert.equal(mock.requests.length, 2);
    assert.ok(mock.requests[0].body.output_config);
    assert.equal('output_config' in mock.requests[1].body, false);
    assert.equal(mock.requests[1].body.max_tokens, 16000);
  });

  test('model with a small output cap: retried with a smaller max_tokens', async () => {
    const bad = (msg) => () => ({
      status: 400,
      json: { type: 'error', error: { type: 'invalid_request_error', message: msg } },
    });
    mock.queue.anthropic.push(bad('output_config unsupported'), bad('max_tokens: 16000 > 4096'));
    const r = await post(proxy.url, validBody({ model: 'claude-tiny' }));
    assert.equal(r.status, 200);
    assert.deepEqual(mock.requests.map((q) => q.body.max_tokens), [16000, 16000, 4096]);
  });

  test('a 400 that persists becomes upstream_rejected, key scrubbed', async () => {
    const echo = () => ({
      status: 400,
      json: { type: 'error', error: { type: 'invalid_request_error', message: `bad request for ${KEY}` } },
    });
    mock.queue.anthropic.push(echo, echo, echo);
    const r = await post(proxy.url, validBody());
    assert.equal(r.status, 400);
    assert.equal(code(r), 'upstream_rejected');
    assert.ok(!r.text.includes(KEY));
    assert.match(r.json.error.message, /\[key\]/);
  });

  const upstreamError = (status, type) => () => ({
    status,
    json: { type: 'error', error: { type, message: 'boom' } },
  });

  for (const [status, type, expectStatus, expectCode] of [
    [401, 'authentication_error', 401, 'key_rejected'],
    [403, 'permission_error', 401, 'key_rejected'],
    [429, 'rate_limit_error', 429, 'rate_limited'],
    [404, 'not_found_error', 400, 'model_not_found'],
    [500, 'api_error', 502, 'upstream_error'],
    [529, 'overloaded_error', 502, 'upstream_error'],
  ]) {
    test(`upstream ${status} -> ${expectStatus} ${expectCode}`, async () => {
      mock.queue.anthropic.push(upstreamError(status, type));
      const r = await post(proxy.url, validBody());
      assert.equal(r.status, expectStatus);
      assert.equal(code(r), expectCode);
      assert.equal(mock.requests.length, 1, 'no retry on non-400');
    });
  }

  test('refusal', async () => {
    mock.queue.anthropic.push(() => mock.ok.anthropic('', { stop_reason: 'refusal' }));
    const r = await post(proxy.url, validBody());
    assert.equal(r.status, 422);
    assert.equal(code(r), 'refused');
  });

  test('truncated', async () => {
    mock.queue.anthropic.push(() => mock.ok.anthropic('{"tasks":[', { stop_reason: 'max_tokens' }));
    const r = await post(proxy.url, validBody());
    assert.equal(r.status, 502);
    assert.equal(code(r), 'truncated');
  });

  test('answer that is not JSON', async () => {
    mock.queue.anthropic.push(() => mock.ok.anthropic('Sorry, I cannot do that.'));
    const r = await post(proxy.url, validBody());
    assert.equal(r.status, 502);
    assert.equal(code(r), 'invalid_output');
  });

  test('JSON without usable tasks', async () => {
    mock.queue.anthropic.push(() => mock.ok.anthropic('{"tasks":[{"title":""}]}'));
    const r = await post(proxy.url, validBody());
    assert.equal(code(r), 'invalid_output');
  });

  test('fenced JSON is accepted', async () => {
    mock.queue.anthropic.push(() => mock.ok.anthropic('```json\n' + JSON.stringify(PLAN) + '\n```'));
    const r = await post(proxy.url, validBody());
    assert.equal(r.status, 200);
  });
});

describe('OpenAI', () => {
  const body = (over) => validBody({ provider: 'openai', model: 'gpt-test', ...over });

  test('success: request shape', async () => {
    const r = await post(proxy.url, body());
    assert.equal(r.status, 200);
    assert.equal(r.json.tasks.length, 2);

    const up = mock.requests[0];
    assert.equal(up.path, '/v1/chat/completions');
    assert.equal(up.headers.authorization, `Bearer ${KEY}`);
    assert.equal(up.body.model, 'gpt-test');
    assert.deepEqual(up.body.response_format, { type: 'json_object' });
    assert.deepEqual(up.body.messages.map((m) => m.role), ['system', 'user']);
    assert.match(up.body.messages[0].content, /JSON/);
    assert.equal(up.body.messages[1].content, `Goal:\n${validBody().text}`);
  });

  test('errors', async () => {
    const err = (status, message = 'x') => () => ({ status, json: { error: { message } } });
    mock.queue.openai.push(err(401));
    assert.equal(code(await post(proxy.url, body())), 'key_rejected');
    mock.queue.openai.push(err(429));
    assert.equal(code(await post(proxy.url, body())), 'rate_limited');
    mock.queue.openai.push(err(404));
    assert.equal(code(await post(proxy.url, body())), 'model_not_found');
    mock.queue.openai.push(err(500));
    assert.equal(code(await post(proxy.url, body())), 'upstream_error');
    mock.queue.openai.push(err(400, `bad ${KEY}`));
    const r = await post(proxy.url, body());
    assert.equal(code(r), 'upstream_rejected');
    assert.ok(!r.text.includes(KEY));
  });

  test('refusal and length', async () => {
    mock.queue.openai.push(() => ({
      status: 200,
      json: { choices: [{ message: { content: null, refusal: 'no' }, finish_reason: 'stop' }] },
    }));
    assert.equal(code(await post(proxy.url, body())), 'refused');
    mock.queue.openai.push(() => mock.ok.openai('{"tasks":[', { finish_reason: 'length' }));
    assert.equal(code(await post(proxy.url, body())), 'truncated');
  });
});

describe('Gemini', () => {
  const body = (over) => validBody({ provider: 'gemini', model: 'gemini-test', ...over });

  test('success: request shape', async () => {
    const r = await post(proxy.url, body());
    assert.equal(r.status, 200);

    const up = mock.requests[0];
    assert.equal(up.path, '/v1beta/models/gemini-test:generateContent');
    assert.equal(up.headers['x-goog-api-key'], KEY);
    assert.ok(!up.path.includes(KEY), 'key must not be in the URL');
    assert.equal(up.body.generationConfig.responseMimeType, 'application/json');
    assert.match(up.body.systemInstruction.parts[0].text, /Tuesday 2026-11-24/);
    assert.equal(up.body.contents[0].parts[0].text, `Goal:\n${validBody().text}`);
  });

  test('bad key arrives as 400 "API key not valid"', async () => {
    mock.queue.gemini.push(() => ({
      status: 400,
      json: { error: { message: 'API key not valid. Please pass a valid API key.' } },
    }));
    const r = await post(proxy.url, body());
    assert.equal(r.status, 401);
    assert.equal(code(r), 'key_rejected');
  });

  test('blocked, safety stop and truncation', async () => {
    mock.queue.gemini.push(() => ({ status: 200, json: { promptFeedback: { blockReason: 'SAFETY' } } }));
    assert.equal(code(await post(proxy.url, body())), 'refused');
    mock.queue.gemini.push(() => mock.ok.gemini('', { finishReason: 'SAFETY' }));
    assert.equal(code(await post(proxy.url, body())), 'refused');
    mock.queue.gemini.push(() => mock.ok.gemini('{"tasks":[', { finishReason: 'MAX_TOKENS' }));
    assert.equal(code(await post(proxy.url, body())), 'truncated');
  });

  test('multi-part answers are joined', async () => {
    const text = JSON.stringify(PLAN);
    mock.queue.gemini.push(() => ({
      status: 200,
      json: { candidates: [{ content: { parts: [{ text: text.slice(0, 20) }, { text: text.slice(20) }] }, finishReason: 'STOP' }] },
    }));
    assert.equal((await post(proxy.url, body())).status, 200);
  });
});

describe('input validation (upstream is never called)', () => {
  const cases = [
    ['unknown provider', validBody({ provider: 'cohere' }), /provider/],
    ['missing model', validBody({ model: undefined }), /model/],
    ['model with path chars', validBody({ model: '../../etc' }), /model/],
    ['model with spaces', validBody({ model: 'a b' }), /model/],
    ['empty text', validBody({ text: '   ' }), /text/],
    ['long text', validBody({ text: 'x'.repeat(2001) }), /text/],
    ['bad date', validBody({ today: '2026-02-30' }), /today/],
    ['bad timezone', validBody({ timezone: 'Not a zone!' }), /timezone/],
    ['categories not an array', validBody({ categories: 'Work' }), /categories/],
    ['too many categories', validBody({ categories: Array(31).fill('a') }), /categories/],
    ['empty category', validBody({ categories: [''] }), /categories/],
  ];
  for (const [name, body, message] of cases) {
    test(name, async () => {
      const r = await post(proxy.url, body);
      assert.equal(r.status, 400);
      assert.equal(code(r), 'bad_request');
      assert.match(r.json.error.message, message);
      assert.equal(mock.requests.length, 0);
    });
  }

  test('missing or short key', async () => {
    assert.equal(code(await post(proxy.url, validBody(), { key: null })), 'bad_request');
    assert.equal(code(await post(proxy.url, validBody(), { key: 'short' })), 'bad_request');
    assert.equal(mock.requests.length, 0);
  });

  test('body that is not JSON or not an object', async () => {
    assert.equal((await post(proxy.url, null, { raw: 'nope' })).status, 400);
    assert.equal((await post(proxy.url, null, { raw: '[]' })).status, 400);
    assert.equal((await post(proxy.url, null, { raw: 'null' })).status, 400);
  });

  test('body over the size limit', async () => {
    const r = await post(proxy.url, null, { raw: JSON.stringify({ text: 'x'.repeat(20000) }) });
    assert.equal(r.status, 413);
    assert.equal(code(r), 'payload_too_large');
  });
});

describe('secrets and privacy', () => {
  test('neither the key nor the goal is logged', async () => {
    await post(proxy.url, validBody({ text: 'Secret surprise party for Aunt Marta' }));
    mock.queue.anthropic.push(() => ({
      status: 401,
      json: { type: 'error', error: { type: 'authentication_error', message: `bad ${KEY}` } },
    }));
    await post(proxy.url, validBody({ text: 'Secret surprise party for Aunt Marta' }));

    const logged = JSON.stringify(proxy.logs);
    assert.ok(proxy.logs.length >= 2);
    assert.ok(!logged.includes(KEY));
    assert.ok(!logged.includes('Marta'));
    for (const line of proxy.logs) {
      assert.deepEqual(Object.keys(line).sort(), ['ms', 'method', 'path', 'provider', 'status'].sort());
    }
  });

  test('an unexpected crash returns a generic message', async () => {
    // Anthropic answer with a shape the SDK parses but sanitizePlan chokes on is
    // covered above; force a real exception with a body that is not an object.
    mock.queue.anthropic.push(() => mock.ok.anthropic('null'));
    const r = await post(proxy.url, validBody());
    assert.equal(r.status, 502);
    assert.ok(!r.text.includes('TypeError'));
  });
});

describe('upstream trouble', () => {
  test('unreachable provider', async () => {
    const dead = await startProxy('http://127.0.0.1:1');
    try {
      for (const provider of ['anthropic', 'openai', 'gemini']) {
        const r = await post(dead.url, validBody({ provider, model: 'm' }));
        assert.equal(r.status, 502, provider);
        assert.equal(code(r), 'upstream_unreachable', provider);
      }
    } finally {
      await dead.close();
    }
  });

  test('provider that never answers times out', async () => {
    const quick = await startProxy(mock.url, { upstreamTimeoutMs: 300 });
    try {
      for (const provider of ['anthropic', 'openai', 'gemini']) {
        mock.queue[provider].push(() => ({ hang: true }));
        const r = await post(quick.url, validBody({ provider, model: 'm' }));
        assert.equal(r.status, 504, provider);
        assert.equal(code(r), 'upstream_timeout', provider);
      }
    } finally {
      await quick.close();
    }
  });
});

describe('access token', () => {
  test('required when configured; healthz stays open', async () => {
    const guarded = await startProxy(mock.url, { accessToken: 'letmein-123' });
    try {
      let r = await post(guarded.url, validBody());
      assert.equal(r.status, 401);
      assert.equal(code(r), 'proxy_token');

      r = await post(guarded.url, validBody(), { headers: { 'x-proxy-token': 'wrong' } });
      assert.equal(code(r), 'proxy_token');
      assert.equal(mock.requests.length, 0);

      r = await post(guarded.url, validBody(), { headers: { 'x-proxy-token': 'letmein-123' } });
      assert.equal(r.status, 200);

      assert.equal((await fetch(`${guarded.url}/healthz`)).status, 200);
    } finally {
      await guarded.close();
    }
  });
});

describe('rate limit', () => {
  test('per client, with Retry-After; healthz is not counted', async () => {
    const limited = await startProxy(mock.url, { rateLimitMax: 3, rateLimitWindowMs: 60_000 });
    try {
      for (let i = 0; i < 3; i++) {
        assert.equal((await post(limited.url, validBody())).status, 200);
      }
      const r = await post(limited.url, validBody());
      assert.equal(r.status, 429);
      assert.equal(code(r), 'rate_limited');
      assert.ok(Number(r.headers.get('retry-after')) >= 1);
      assert.equal(mock.requests.length, 3, 'blocked request never reaches the provider');
      assert.equal((await fetch(`${limited.url}/healthz`)).status, 200);
    } finally {
      await limited.close();
    }
  });

  test('X-Forwarded-For is only honoured behind a trusted proxy', async () => {
    const ip = (n) => ({ 'x-forwarded-for': `10.0.0.${n}` });

    const trusting = await startProxy(mock.url, { rateLimitMax: 1, trustProxy: true });
    try {
      assert.equal((await post(trusting.url, validBody(), { headers: ip(1) })).status, 200);
      assert.equal((await post(trusting.url, validBody(), { headers: ip(2) })).status, 200);
      assert.equal((await post(trusting.url, validBody(), { headers: ip(1) })).status, 429);
    } finally {
      await trusting.close();
    }

    const direct = await startProxy(mock.url, { rateLimitMax: 1 });
    try {
      assert.equal((await post(direct.url, validBody(), { headers: ip(1) })).status, 200);
      // A spoofed header must not buy a fresh allowance.
      assert.equal((await post(direct.url, validBody(), { headers: ip(2) })).status, 429);
    } finally {
      await direct.close();
    }
  });
});
