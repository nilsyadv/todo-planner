import { createHash, timingSafeEqual } from 'node:crypto';

import { ApiError } from './errors.js';
import { parseResetMailRequest, sendResetMail } from './mail.js';
import {
  buildSystemPrompt,
  buildUserMessage,
  isValidDate,
  sanitizePlan,
} from './plan.js';
import {
  DEFAULT_URLS,
  generatePlanJson,
  isValidModel,
  PROVIDERS,
} from './providers.js';

export const DEFAULT_CONFIG = {
  /** Shared secret the app sends as X-Proxy-Token. Empty = no check. */
  accessToken: '',
  maxBodyBytes: 16 * 1024,
  /** Requests per IP per window. */
  rateLimitMax: 30,
  rateLimitWindowMs: 10 * 60 * 1000,
  upstreamTimeoutMs: 60_000,
  /** Read the client IP from X-Forwarded-For (only behind your own reverse proxy). */
  trustProxy: false,
  urls: DEFAULT_URLS,
  /**
   * Password-reset mail. Without `apiKey` the endpoint answers 503
   * `mail_not_configured` and the app falls back.
   */
  mail: {
    apiKey: '',
    from: '',
    url: 'https://api.resend.com/emails',
    appName: 'TODO Planner',
    timeoutMs: 15_000,
  },
  resetMailPerIp: 10,
  resetMailPerAddress: 3,
  resetMailWindowMs: 60 * 60 * 1000,
  /** Receives one line per request: never a body, never a key. */
  log: (line) => console.log(JSON.stringify(line)),
};

const MAX_TEXT = 2000;
const TZ_RE = /^[A-Za-z][A-Za-z0-9_+\-/]{0,63}$/;

/** Sliding-window counter per key. */
export class RateLimiter {
  constructor(max, windowMs) {
    this.max = max;
    this.windowMs = windowMs;
    this.hits = new Map();
  }

  /** Records a request. Returns seconds to wait when over the limit, else 0. */
  hit(key, now = Date.now()) {
    const since = now - this.windowMs;
    const list = (this.hits.get(key) ?? []).filter((t) => t > since);
    if (list.length >= this.max) {
      this.hits.set(key, list);
      return Math.max(1, Math.ceil((list[0] + this.windowMs - now) / 1000));
    }
    list.push(now);
    this.hits.set(key, list);
    if (this.hits.size > 10_000) this.#prune(since);
    return 0;
  }

  #prune(since) {
    for (const [k, list] of this.hits) {
      if (list.every((t) => t <= since)) this.hits.delete(k);
    }
  }
}

function sameSecret(a, b) {
  // Hash first so lengths match and timing does not leak the length.
  const ha = createHash('sha256').update(a).digest();
  const hb = createHash('sha256').update(b).digest();
  return timingSafeEqual(ha, hb);
}

async function readBody(req, maxBytes) {
  const chunks = [];
  let size = 0;
  for await (const chunk of req) {
    size += chunk.length;
    if (size > maxBytes) {
      throw new ApiError(413, 'payload_too_large', 'Request is too large.');
    }
    chunks.push(chunk);
  }
  return Buffer.concat(chunks).toString('utf8');
}

/** Validates the app's request. Everything is checked; nothing is trusted. */
export function parsePlanRequest(rawBody, headers) {
  let body;
  try {
    body = JSON.parse(rawBody);
  } catch {
    throw new ApiError(400, 'bad_request', 'Body must be JSON.');
  }
  if (body === null || typeof body !== 'object' || Array.isArray(body)) {
    throw new ApiError(400, 'bad_request', 'Body must be a JSON object.');
  }

  const bad = (m) => new ApiError(400, 'bad_request', m);

  if (!PROVIDERS.includes(body.provider)) {
    throw bad(`provider must be one of: ${PROVIDERS.join(', ')}.`);
  }
  if (!isValidModel(body.model)) throw bad('model is missing or has invalid characters.');

  const text = typeof body.text === 'string' ? body.text.trim() : '';
  if (!text) throw bad('text is required.');
  if (text.length > MAX_TEXT) throw bad(`text is longer than ${MAX_TEXT} characters.`);

  if (!isValidDate(body.today)) throw bad('today must be a date like 2026-11-24.');
  if (typeof body.timezone !== 'string' || !TZ_RE.test(body.timezone)) {
    throw bad('timezone must be an IANA name like Asia/Kolkata.');
  }

  let categories = [];
  if (body.categories !== undefined) {
    if (
      !Array.isArray(body.categories) ||
      body.categories.length > 30 ||
      body.categories.some((c) => typeof c !== 'string' || c.length === 0 || c.length > 60)
    ) {
      throw bad('categories must be up to 30 short strings.');
    }
    categories = body.categories;
  }

  const apiKey = headers['x-provider-key'];
  if (typeof apiKey !== 'string' || apiKey.length < 8 || apiKey.length > 400) {
    throw new ApiError(400, 'bad_request', 'X-Provider-Key header is missing.');
  }

  return {
    provider: body.provider,
    model: body.model,
    text,
    today: body.today,
    timezone: body.timezone,
    categories,
    apiKey,
  };
}

/**
 * Builds the request handler. Kept free of `listen` so tests can mount it on
 * an ephemeral port.
 */
export function createApp(overrides = {}) {
  const config = { ...DEFAULT_CONFIG, ...overrides };
  const limiter = new RateLimiter(config.rateLimitMax, config.rateLimitWindowMs);
  const mailIpLimiter = new RateLimiter(config.resetMailPerIp, config.resetMailWindowMs);
  const mailAddressLimiter = new RateLimiter(
    config.resetMailPerAddress,
    config.resetMailWindowMs,
  );

  function clientIp(req) {
    if (config.trustProxy) {
      const fwd = req.headers['x-forwarded-for'];
      if (typeof fwd === 'string' && fwd) return fwd.split(',')[0].trim();
    }
    return req.socket.remoteAddress ?? 'unknown';
  }

  function send(res, status, payload, extraHeaders = {}) {
    const json = JSON.stringify(payload);
    res.writeHead(status, {
      'content-type': 'application/json; charset=utf-8',
      'content-length': Buffer.byteLength(json),
      'cache-control': 'no-store',
      'x-content-type-options': 'nosniff',
      ...extraHeaders,
    });
    res.end(json);
  }

  function checkToken(req) {
    if (!config.accessToken) return;
    const sent = req.headers['x-proxy-token'];
    if (typeof sent !== 'string' || !sameSecret(sent, config.accessToken)) {
      throw new ApiError(401, 'proxy_token', 'The proxy access token is wrong or missing.');
    }
  }

  function tooMany(wait) {
    return new ApiError(429, 'rate_limited', 'Too many requests. Try again later.', {
      'retry-after': String(wait),
    });
  }

  /** POST /v1/mail/reset: emails a temporary password (fixed template). */
  async function resetMail(req, res) {
    if (req.method !== 'POST') throw new ApiError(405, 'bad_request', 'Use POST.');
    checkToken(req);
    if (!config.mail?.apiKey || !config.mail?.from) {
      throw new ApiError(503, 'mail_not_configured', 'This server cannot send email yet.');
    }
    const ipWait = mailIpLimiter.hit(clientIp(req));
    if (ipWait > 0) throw tooMany(ipWait);

    const input = parseResetMailRequest(await readBody(req, 2048));
    // Per address too: nobody can flood one inbox from many IPs.
    const addressWait = mailAddressLimiter.hit(input.email);
    if (addressWait > 0) throw tooMany(addressWait);

    await sendResetMail(input, config.mail, config.mailFetch ?? fetch);
    send(res, 200, { sent: true });
  }

  async function route(req, res, info) {
    const path = new URL(req.url ?? '/', 'http://x').pathname;
    info.path = path;

    if (path === '/healthz') {
      if (req.method !== 'GET') throw new ApiError(405, 'bad_request', 'Use GET.');
      return send(res, 200, { ok: true });
    }
    if (path === '/v1/mail/reset') return resetMail(req, res);
    if (path !== '/v1/plan') throw new ApiError(404, 'not_found', 'Not found.');
    if (req.method !== 'POST') throw new ApiError(405, 'bad_request', 'Use POST.');

    if (config.accessToken) {
      const sent = req.headers['x-proxy-token'];
      if (typeof sent !== 'string' || !sameSecret(sent, config.accessToken)) {
        throw new ApiError(401, 'proxy_token', 'The proxy access token is wrong or missing.');
      }
    }

    const wait = limiter.hit(clientIp(req));
    if (wait > 0) {
      throw new ApiError(429, 'rate_limited', 'Too many requests. Try again later.', {
        'retry-after': String(wait),
      });
    }

    const rawBody = await readBody(req, config.maxBodyBytes);
    const input = parsePlanRequest(rawBody, req.headers);
    info.provider = input.provider;

    const raw = await generatePlanJson({
      provider: input.provider,
      model: input.model,
      apiKey: input.apiKey,
      system: buildSystemPrompt(input),
      user: buildUserMessage(input.text),
      timeoutMs: config.upstreamTimeoutMs,
      urls: config.urls,
    });

    send(res, 200, sanitizePlan(raw, { today: input.today }));
  }

  async function handler(req, res) {
    const started = Date.now();
    const info = { path: req.url, provider: undefined };
    try {
      await route(req, res, info);
    } catch (e) {
      const err =
        e instanceof ApiError
          ? e
          : new ApiError(500, 'upstream_error', 'Something went wrong on the server.');
      if (!(e instanceof ApiError)) {
        // Log the class only: the message could carry request content.
        config.log({ level: 'error', error: e?.name ?? 'Error' });
      }
      if (!res.headersSent) {
        send(res, err.status, { error: { code: err.code, message: err.message } }, err.extraHeaders);
      }
    }
    config.log({
      method: req.method,
      path: info.path,
      status: res.statusCode,
      ms: Date.now() - started,
      ...(info.provider ? { provider: info.provider } : {}),
    });
  }

  return { handler, config };
}
