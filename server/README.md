# Planner proxy

A small self-hosted server for the app's **AI planner**. The app sends a goal
("prepare for my exam in 3 weeks"); the proxy asks an AI model and returns a
list of tasks the user can accept or edit.

**Bring your own key.** Each user enters their own AI provider key in the app.
The key travels with each request (`X-Provider-Key`), is used for that one call
to the provider, and is never stored or logged. Run this server yourself and
put it behind HTTPS: anyone who can read the traffic to it can read the keys.

Supported providers: `anthropic`, `openai`, `gemini`. The model name is free
text chosen by the user.

- Node 20+, one dependency (`@anthropic-ai/sdk`).
- No database, no state besides an in-memory rate limiter.

## Run

```bash
npm ci
npm start                       # http://0.0.0.0:8787
npm test                        # no network, no keys: uses local mock providers
```

Docker:

```bash
docker build -t planner-proxy .
docker run -d --restart unless-stopped -p 8787:8787 \
  -e PROXY_ACCESS_TOKEN=change-me \
  planner-proxy
```

## Configuration (environment)

| Variable | Default | Meaning |
|---|---|---|
| `PORT` / `HOST` | `8787` / `0.0.0.0` | Listen address |
| `PROXY_ACCESS_TOKEN` | empty | If set, the app must send the same value as `X-Proxy-Token`. Keeps strangers from using your server. Recommended |
| `RATE_LIMIT_MAX` | `30` | Requests per client per window |
| `RATE_LIMIT_WINDOW_SEC` | `600` | Window length |
| `UPSTREAM_TIMEOUT_MS` | `60000` | Give up on the AI provider after this long |
| `MAX_BODY_BYTES` | `16384` | Request size limit |
| `TRUST_PROXY` | `false` | `true` only behind your own reverse proxy: then the client IP comes from `X-Forwarded-For`. Leave `false` when the port is exposed directly, or clients can spoof their way past the rate limit |

### Password-reset mail (optional)

The app's "Forgot password?" asks this server to email a temporary password.
The server only relays: it sends a fixed message (the address and the
temporary password are the only things the caller controls), keeps nothing and
logs neither. Without these settings the endpoint answers `503
mail_not_configured` and the app explains that.

| Variable | Default | Meaning |
|---|---|---|
| `MAIL_API_KEY` | empty | Key of a transactional-email service (Resend, or any service with the same request shape, e.g. Brevo / Mailgun via a compatible endpoint) |
| `MAIL_FROM` | empty | Sender, e.g. `TODO Planner <no-reply@yourdomain.com>` (a domain you verified with the service) |
| `MAIL_API_URL` | `https://api.resend.com/emails` | The service's send endpoint |
| `MAIL_APP_NAME` | `TODO Planner` | Name used in the message |

Limits: 10 requests per IP and 3 per address per hour; the `X-Proxy-Token` is
required when `PROXY_ACCESS_TOKEN` is set.

`POST /v1/mail/reset` with `{ "email": "...", "tempPassword": "8-32 letters/digits", "validMinutes": 30 }`
returns `{ "sent": true }`. Errors: `bad_request` 400, `proxy_token` 401,
`rate_limited` 429, `mail_failed` 502, `mail_not_configured` 503.

## HTTPS

The app refuses plain `http://` in release builds. Terminate TLS in front of
this server, for example with Caddy:

```
planner.example.com {
    reverse_proxy localhost:8787
}
```

and set `TRUST_PROXY=true`.

## API

`GET /healthz` -> `{"ok":true}`

`POST /v1/plan`

Headers: `Content-Type: application/json`, `X-Provider-Key: <the user's key>`,
and `X-Proxy-Token` if you set `PROXY_ACCESS_TOKEN`.

```json
{
  "provider": "anthropic",
  "model": "claude-opus-5-5",
  "text": "Plan my week to prepare for an exam",
  "today": "2026-11-24",
  "timezone": "Asia/Kolkata",
  "categories": ["Work", "Study"]
}
```

Answer:

```json
{
  "summary": "A week of focused revision",
  "tasks": [
    {
      "title": "Revise chapter 1",
      "notes": "optional",
      "date": "2026-11-25",
      "time": "09:00",
      "priority": "high",
      "category": "Study",
      "subtasks": ["summarise", "practice questions"],
      "repeat": { "frequency": "weekly", "interval": 1, "weekdays": [1, 3] },
      "reminderMinutesBefore": 15
    }
  ]
}
```

Only `title` is always present. Everything the model returns is validated and
cleaned here (dates, times, enums, lengths, at most 20 tasks), so the app can
trust the shape.

Errors: `{"error": {"code": "...", "message": "..."}}`.

| code | HTTP | meaning |
|---|---|---|
| `bad_request` | 400 | Invalid input |
| `proxy_token` | 401 | `X-Proxy-Token` wrong or missing |
| `key_rejected` | 401 | The AI provider rejected the user's key |
| `rate_limited` | 429 | This proxy's limit, or the provider's |
| `model_not_found` | 400 | The provider does not know the model |
| `upstream_rejected` | 400 | The provider refused the request (message included) |
| `refused` | 422 | The model declined the goal |
| `truncated` / `invalid_output` | 502 | Unusable answer from the model |
| `upstream_timeout` | 504 | Provider too slow |
| `upstream_unreachable` / `upstream_error` | 502 | Provider unreachable or failing |
| `payload_too_large` | 413 | Body over `MAX_BODY_BYTES` |

## How each provider is called

- **Anthropic** (official SDK): Messages API with `output_config.format`
  (JSON schema). No forced `tool_choice`, no `thinking`/`effort`, so any model
  works. Models that do not support structured outputs, or have a smaller
  output limit, get the same request without them.
- **OpenAI**: Chat Completions with `response_format: json_object`.
- **Gemini**: `generateContent` with `responseMimeType: application/json`.

Request shapes were checked against local mock servers only; try each
provider once with a real key before relying on it.

## Privacy

Request text and keys are not logged: log lines contain method, path, status,
duration and provider. The goal text is sent to the AI provider the user chose.
