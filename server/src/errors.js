/**
 * An error that is safe to send to the app: `message` never contains the
 * caller's API key or any upstream internals.
 *
 * `code` is a stable string the app switches on:
 *   bad_request, proxy_token, key_rejected, rate_limited, model_not_found,
 *   upstream_rejected, upstream_timeout, upstream_unreachable, upstream_error,
 *   refused, truncated, invalid_output, payload_too_large, not_found
 */
export class ApiError extends Error {
  constructor(status, code, message, extraHeaders = {}) {
    super(message);
    this.name = 'ApiError';
    this.status = status;
    this.code = code;
    this.extraHeaders = extraHeaders;
  }
}

/** Removes the key (and anything that looks like one) from upstream text. */
export function redact(text, apiKey) {
  let out = String(text ?? '');
  if (apiKey) out = out.split(apiKey).join('[key]');
  // sk-..., AIza..., long opaque tokens
  out = out.replace(/\b(sk-[A-Za-z0-9_-]{8,}|AIza[0-9A-Za-z_-]{20,})\b/g, '[key]');
  return out.length > 300 ? `${out.slice(0, 300)}…` : out;
}
