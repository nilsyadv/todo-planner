import Anthropic from '@anthropic-ai/sdk';

import { ApiError, redact } from './errors.js';
import { PLAN_SCHEMA } from './plan.js';

export const PROVIDERS = ['anthropic', 'openai', 'gemini'];

export const DEFAULT_URLS = {
  anthropic: undefined, // the SDK's own default
  openai: 'https://api.openai.com',
  gemini: 'https://generativelanguage.googleapis.com',
};

// Model names go into a URL path (Gemini) and a JSON field: keep them plain.
const MODEL_RE = /^[A-Za-z0-9][A-Za-z0-9._:-]{0,99}$/;
export const isValidModel = (m) => typeof m === 'string' && MODEL_RE.test(m);

/**
 * Asks the provider for a plan and returns the parsed (unvalidated) JSON.
 * The caller's key is used for this one call only: it is never stored or
 * logged, and error messages are scrubbed of it.
 */
export async function generatePlanJson({
  provider,
  model,
  apiKey,
  system,
  user,
  timeoutMs,
  urls = DEFAULT_URLS,
}) {
  const args = { model, apiKey, system, user, timeoutMs };
  switch (provider) {
    case 'anthropic':
      return anthropicPlan({ ...args, baseUrl: urls.anthropic });
    case 'openai':
      return openaiPlan({ ...args, baseUrl: urls.openai ?? DEFAULT_URLS.openai });
    case 'gemini':
      return geminiPlan({ ...args, baseUrl: urls.gemini ?? DEFAULT_URLS.gemini });
    default:
      throw new ApiError(400, 'bad_request', 'Unknown provider.');
  }
}

// ------------------------------------------------------------- Anthropic

async function anthropicPlan({ model, apiKey, system, user, timeoutMs, baseUrl }) {
  const client = new Anthropic({
    apiKey,
    baseURL: baseUrl,
    maxRetries: 0,
    timeout: timeoutMs,
  });

  // No forced tool_choice (rejected by current models), no thinking/effort
  // settings (the caller may pick any model). Structured outputs first; an
  // older model that does not know them, or has a smaller output cap, gets
  // the same request without.
  const variants = [
    { format: true, maxTokens: 16000 },
    { format: false, maxTokens: 16000 },
    { format: false, maxTokens: 4096 },
  ];

  let response;
  let lastError;
  for (const v of variants) {
    try {
      response = await client.messages.create({
        model,
        max_tokens: v.maxTokens,
        system,
        messages: [{ role: 'user', content: user }],
        ...(v.format
          ? { output_config: { format: { type: 'json_schema', schema: PLAN_SCHEMA } } }
          : {}),
      });
      break;
    } catch (e) {
      lastError = e;
      if (!(e instanceof Anthropic.BadRequestError)) throw mapAnthropicError(e, apiKey);
    }
  }
  if (!response) throw mapAnthropicError(lastError, apiKey);

  if (response.stop_reason === 'refusal') {
    throw new ApiError(
      422,
      'refused',
      'The AI model declined this request. Try rephrasing your goal.',
    );
  }
  if (response.stop_reason === 'max_tokens') {
    throw new ApiError(502, 'truncated', 'The AI answer was cut off. Try a shorter goal.');
  }

  const text = response.content
    .filter((b) => b.type === 'text')
    .map((b) => b.text)
    .join('');
  return parseJsonText(text);
}

function mapAnthropicError(e, apiKey) {
  if (e instanceof ApiError) return e;
  if (e instanceof Anthropic.AuthenticationError || e instanceof Anthropic.PermissionDeniedError) {
    return new ApiError(401, 'key_rejected', 'The AI provider rejected the API key.');
  }
  if (e instanceof Anthropic.RateLimitError) {
    return new ApiError(429, 'rate_limited', 'The AI provider is rate limiting this key. Try again soon.');
  }
  if (e instanceof Anthropic.NotFoundError) {
    return new ApiError(400, 'model_not_found', 'The AI provider does not know this model name.');
  }
  if (e instanceof Anthropic.APIConnectionTimeoutError) {
    return new ApiError(504, 'upstream_timeout', 'The AI provider took too long to answer.');
  }
  if (e instanceof Anthropic.APIConnectionError) {
    return new ApiError(502, 'upstream_unreachable', 'Could not reach the AI provider.');
  }
  if (e instanceof Anthropic.BadRequestError) {
    return new ApiError(400, 'upstream_rejected', `The AI provider rejected the request: ${redact(e.message, apiKey)}`);
  }
  return new ApiError(502, 'upstream_error', 'The AI provider returned an error.');
}

// ---------------------------------------------------------------- OpenAI

async function openaiPlan({ model, apiKey, system, user, timeoutMs, baseUrl }) {
  const body = await postJson({
    url: `${baseUrl}/v1/chat/completions`,
    headers: { authorization: `Bearer ${apiKey}` },
    payload: {
      model,
      messages: [
        { role: 'system', content: system },
        { role: 'user', content: user },
      ],
      response_format: { type: 'json_object' },
    },
    timeoutMs,
    apiKey,
  });

  const choice = body?.choices?.[0];
  if (choice?.message?.refusal) {
    throw new ApiError(422, 'refused', 'The AI model declined this request. Try rephrasing your goal.');
  }
  if (choice?.finish_reason === 'length') {
    throw new ApiError(502, 'truncated', 'The AI answer was cut off. Try a shorter goal.');
  }
  return parseJsonText(choice?.message?.content ?? '');
}

// ---------------------------------------------------------------- Gemini

async function geminiPlan({ model, apiKey, system, user, timeoutMs, baseUrl }) {
  const body = await postJson({
    url: `${baseUrl}/v1beta/models/${encodeURIComponent(model)}:generateContent`,
    headers: { 'x-goog-api-key': apiKey },
    payload: {
      systemInstruction: { parts: [{ text: system }] },
      contents: [{ role: 'user', parts: [{ text: user }] }],
      generationConfig: { responseMimeType: 'application/json' },
    },
    timeoutMs,
    apiKey,
  });

  if (body?.promptFeedback?.blockReason) {
    throw new ApiError(422, 'refused', 'The AI model declined this request. Try rephrasing your goal.');
  }
  const candidate = body?.candidates?.[0];
  if (candidate?.finishReason === 'SAFETY' || candidate?.finishReason === 'PROHIBITED_CONTENT') {
    throw new ApiError(422, 'refused', 'The AI model declined this request. Try rephrasing your goal.');
  }
  if (candidate?.finishReason === 'MAX_TOKENS') {
    throw new ApiError(502, 'truncated', 'The AI answer was cut off. Try a shorter goal.');
  }
  const text = (candidate?.content?.parts ?? []).map((p) => p.text ?? '').join('');
  return parseJsonText(text);
}

// --------------------------------------------------------------- shared

async function postJson({ url, headers, payload, timeoutMs, apiKey }) {
  let res;
  try {
    res = await fetch(url, {
      method: 'POST',
      headers: { 'content-type': 'application/json', ...headers },
      body: JSON.stringify(payload),
      signal: AbortSignal.timeout(timeoutMs),
    });
  } catch (e) {
    if (e?.name === 'TimeoutError' || e?.name === 'AbortError') {
      throw new ApiError(504, 'upstream_timeout', 'The AI provider took too long to answer.');
    }
    throw new ApiError(502, 'upstream_unreachable', 'Could not reach the AI provider.');
  }

  if (res.ok) {
    try {
      return await res.json();
    } catch {
      throw new ApiError(502, 'upstream_error', 'The AI provider sent an unreadable answer.');
    }
  }

  let detail = '';
  try {
    const err = await res.json();
    detail = err?.error?.message ?? '';
  } catch {
    // body was not JSON
  }

  // Gemini answers a bad key with 400 "API key not valid".
  if (res.status === 401 || res.status === 403 || (res.status === 400 && /api key/i.test(detail))) {
    throw new ApiError(401, 'key_rejected', 'The AI provider rejected the API key.');
  }
  if (res.status === 404) {
    throw new ApiError(400, 'model_not_found', 'The AI provider does not know this model name.');
  }
  if (res.status === 429) {
    throw new ApiError(429, 'rate_limited', 'The AI provider is rate limiting this key. Try again soon.');
  }
  if (res.status === 400) {
    throw new ApiError(400, 'upstream_rejected', `The AI provider rejected the request: ${redact(detail, apiKey)}`);
  }
  throw new ApiError(502, 'upstream_error', 'The AI provider returned an error.');
}

/** Model text -> JSON. Tolerates markdown fences and stray prose around it. */
export function parseJsonText(text) {
  const trimmed = String(text ?? '')
    .trim()
    .replace(/^```(?:json)?\s*/i, '')
    .replace(/\s*```$/, '');
  try {
    return JSON.parse(trimmed);
  } catch {
    const start = trimmed.indexOf('{');
    const end = trimmed.lastIndexOf('}');
    if (start !== -1 && end > start) {
      try {
        return JSON.parse(trimmed.slice(start, end + 1));
      } catch {
        // fall through
      }
    }
    throw new ApiError(502, 'invalid_output', 'The AI answer was not valid JSON.');
  }
}
