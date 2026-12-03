# AI planner: setup

The AI planner turns a typed or spoken goal into suggested tasks you accept or
edit. It works with **your own AI key** and **a small proxy server you run**
(`server/` in this repo).

```
phone  --(goal + your key, HTTPS)-->  your proxy  --(your key)-->  AI provider
```

Why a proxy at all: it keeps the prompt and the answer validation in one place,
speaks to three different AI APIs with one app, and checks everything the model
returns before the app sees it.

## 1. Run the proxy

Needs Node 20+. From the repo root:

```bash
cd server
npm ci
PROXY_ACCESS_TOKEN=pick-a-long-random-string npm start
```

It listens on `http://0.0.0.0:8787`. Check it: `curl localhost:8787/healthz`.

For real use put it on a server behind HTTPS (the app refuses plain `http://` in
release builds, because your API key travels in each request). A Docker image
is described in `server/README.md`, with a Caddy example for HTTPS.

Settings and the full API are in `server/README.md`.

## 2. Connect the app

Tasks screen > the sparkle icon > the tune icon (settings):

| Field | What to enter |
|---|---|
| AI provider | Anthropic (Claude), OpenAI or Google Gemini |
| Model | The model name from your account. For Anthropic `claude-opus-5-5` is pre-filled (`claude-haiku-5-5` is cheaper and fast enough for planning). For OpenAI / Gemini type the model name you use, for example `gpt-4o-mini` or `gemini-2.0-flash` |
| API key | Your own key from the provider's console. Stored encrypted on the phone |
| Proxy address | `https://planner.example.com` (no path) |
| Proxy access token | The `PROXY_ACCESS_TOKEN` you set, if any |

To pre-fill the proxy address in a build you give to others:
`flutter run --dart-define=PLANNER_PROXY_URL=https://planner.example.com`

### Trying it on your own network (debug builds only)

Debug builds also accept `http://` so you can test against a laptop:

```bash
# laptop
cd server && npm start
# phone on the same Wi-Fi: proxy address http://192.168.1.20:8787
# Android emulator:        proxy address http://10.0.2.2:8787
```

## 3. Use it

1. Open the planner, type or tap the microphone and speak a goal, for example
   "Prepare for my maths exam on 15 December, about an hour a day".
2. The first time, the app explains what is sent and asks you to agree.
3. Untick suggestions you do not want, tap the pencil to edit one, then
   "Add N tasks".

## What leaves your phone

Sent to your proxy and on to the AI provider you chose: the goal text, today's
date, your time zone and your **category names**. Not sent: your existing tasks,
notes or anything else. Spoken goals are converted to text by the phone's own
speech recognizer first (on many Android phones that recognizer is Google's and
may use the network; that is outside this app).

The proxy does not store or log your key or your goal. Anyone who can read the
traffic between phone and proxy can read the key, which is why HTTPS and a
proxy you control matter.

## Troubleshooting

| Message | Fix |
|---|---|
| "rejected your API key" | Wrong key, or the key is for a different provider than the one selected |
| "proxy access token is wrong" | The token in the app does not match `PROXY_ACCESS_TOKEN` |
| "does not know that model name" | Check the exact model name in your provider account |
| "Could not reach the planner proxy" | Wrong address, proxy not running, or no network. Test `/healthz` in the phone's browser |
| "unexpected response (HTTP 404/502)" | The address points at something other than the proxy, or a reverse proxy is misrouting |
| "Too many requests" | The proxy's per-client limit (`RATE_LIMIT_*`) or your provider's own limit |
| "declined this goal" | The model refused. Rephrase the goal |
| Voice does not start | Allow the microphone permission and make sure a speech recognition service is installed |

## Not verified against live services

The proxy was tested against local mock servers that imitate each provider's
documented API, never against the real services (no keys were used). Try each
provider once with a real key before relying on it.
