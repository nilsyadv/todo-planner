import { createServer } from 'node:http';

import { createApp } from './app.js';

const env = process.env;
const num = (v, fallback) => {
  const n = Number(v);
  return v !== undefined && v !== '' && Number.isFinite(n) ? n : fallback;
};

const accessToken = env.PROXY_ACCESS_TOKEN ?? '';
// Fail closed: without a shared token the proxy is an open relay (anyone can
// drive /v1/mail/reset to send branded reset mail, and /v1/plan to any
// provider). Refuse to start unprotected in production; allow it in dev so the
// LAN flow still works.
if (!accessToken && env.NODE_ENV === 'production') {
  console.error(
    JSON.stringify({
      level: 'fatal',
      error: 'PROXY_ACCESS_TOKEN is required when NODE_ENV=production',
    }),
  );
  process.exit(1);
}

const { handler } = createApp({
  accessToken,
  rateLimitMax: num(env.RATE_LIMIT_MAX, 30),
  rateLimitWindowMs: num(env.RATE_LIMIT_WINDOW_SEC, 600) * 1000,
  upstreamTimeoutMs: num(env.UPSTREAM_TIMEOUT_MS, 60_000),
  maxBodyBytes: num(env.MAX_BODY_BYTES, 16 * 1024),
  trustProxy: env.TRUST_PROXY === 'true',
  mail: {
    apiKey: env.MAIL_API_KEY ?? '',
    from: env.MAIL_FROM ?? '',
    url: env.MAIL_API_URL || 'https://api.resend.com/emails',
    appName: env.MAIL_APP_NAME || 'TODO Planner',
    timeoutMs: 15_000,
  },
});

const port = num(env.PORT, 8787);
const host = env.HOST ?? '0.0.0.0';

const server = createServer(handler);
// A slow client must not hold a connection open forever.
server.headersTimeout = 15_000;
server.requestTimeout = 30_000;

server.listen(port, host, () => {
  console.log(JSON.stringify({ msg: 'planner-proxy listening', host, port }));
});

for (const signal of ['SIGINT', 'SIGTERM']) {
  process.on(signal, () => {
    server.close(() => process.exit(0));
    setTimeout(() => process.exit(0), 5_000).unref();
  });
}
