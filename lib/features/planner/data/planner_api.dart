import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';

import '../domain/ai_plan.dart';
import '../domain/planner_exception.dart';
import '../domain/planner_settings.dart';

/// Asks the planner proxy (server/ in this repo) for a plan.
abstract interface class PlannerApi {
  Future<AiPlan> plan({
    required PlannerSettings settings,
    required String text,
    required DateTime today,
    required String timezone,
    required List<String> categories,
  });
}

class HttpPlannerApi implements PlannerApi {
  HttpPlannerApi(this._client, {this.timeout = const Duration(seconds: 90)});

  final http.Client _client;

  /// A bit longer than the proxy's own limit for the AI provider, so the
  /// proxy's more specific error wins.
  final Duration timeout;

  @override
  Future<AiPlan> plan({
    required PlannerSettings settings,
    required String text,
    required DateTime today,
    required String timezone,
    required List<String> categories,
  }) async {
    if (!settings.isComplete) {
      throw const PlannerException(
        PlannerErrorKind.notConfigured,
        'Set up the AI planner first: provider, model, API key and proxy address.',
      );
    }

    final Uri uri;
    try {
      uri = Uri.parse('${normalizeProxyUrl(settings.proxyUrl)}/v1/plan');
    } on FormatException {
      throw const PlannerException(
        PlannerErrorKind.badRequest,
        'The proxy address is not valid. Check it in settings.',
      );
    }
    final headers = {
      'content-type': 'application/json',
      'x-provider-key': settings.apiKey.trim(),
      if (settings.accessToken.trim().isNotEmpty)
        'x-proxy-token': settings.accessToken.trim(),
    };
    final body = jsonEncode({
      'provider': settings.provider.wire,
      'model': settings.model.trim(),
      'text': text.trim(),
      'today': DateFormat('yyyy-MM-dd').format(today),
      'timezone': timezone,
      'categories': categories,
    });

    final http.Response response;
    try {
      response = await _client
          .post(uri, headers: headers, body: body)
          .timeout(timeout);
    } on TimeoutException {
      throw const PlannerException(
        PlannerErrorKind.timeout,
        'The planner took too long to answer. Try again.',
      );
    } on http.ClientException {
      throw const PlannerException(
        PlannerErrorKind.network,
        'Could not reach the planner proxy. Check your connection and the proxy address.',
      );
    } on FormatException {
      throw const PlannerException(
        PlannerErrorKind.badRequest,
        'The proxy address is not valid.',
      );
    }

    Object? decoded;
    try {
      decoded = jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      decoded = null;
    }

    if (response.statusCode == 200) return AiPlan.fromJson(decoded);
    throw _errorFor(response.statusCode, decoded);
  }

  /// Maps the proxy's `{error: {code, message}}` to something the user can act
  /// on. Unknown codes and non-JSON answers (a wrong address often hits some
  /// other web server) get a generic message with the HTTP status.
  PlannerException _errorFor(int status, Object? body) {
    final error = body is Map<String, dynamic> ? body['error'] : null;
    final code = error is Map<String, dynamic> ? error['code'] : null;
    final message = error is Map<String, dynamic> && error['message'] is String
        ? error['message'] as String
        : null;

    PlannerException make(PlannerErrorKind kind, String fallback) =>
        PlannerException(kind, message ?? fallback);

    switch (code) {
      case 'key_rejected':
        return const PlannerException(
          PlannerErrorKind.keyRejected,
          'The AI provider rejected your API key. Check the key and the provider in settings.',
        );
      case 'proxy_token':
        return const PlannerException(
          PlannerErrorKind.proxyToken,
          'The proxy access token is wrong or missing. Check it in settings.',
        );
      case 'model_not_found':
        return const PlannerException(
          PlannerErrorKind.badRequest,
          'The AI provider does not know that model name. Check it in settings.',
        );
      case 'rate_limited':
        return make(
          PlannerErrorKind.rateLimited,
          'Too many requests. Try again in a little while.',
        );
      case 'upstream_timeout':
        return make(PlannerErrorKind.timeout, 'The AI provider took too long.');
      case 'upstream_unreachable':
        return make(
          PlannerErrorKind.network,
          'The proxy could not reach the AI provider.',
        );
      case 'refused':
        return make(
          PlannerErrorKind.refused,
          'The AI model declined this goal. Try rephrasing it.',
        );
      case 'truncated':
      case 'invalid_output':
        return make(
          PlannerErrorKind.invalidResponse,
          'The AI gave an unusable answer. Try again, or shorten the goal.',
        );
      case 'bad_request':
      case 'upstream_rejected':
      case 'payload_too_large':
        return make(PlannerErrorKind.badRequest, 'The request was rejected.');
      case 'upstream_error':
        return make(
          PlannerErrorKind.server,
          'The AI provider had a problem. Try again.',
        );
    }

    if (status == 429) {
      return const PlannerException(
        PlannerErrorKind.rateLimited,
        'Too many requests. Try again in a little while.',
      );
    }
    return PlannerException(
      PlannerErrorKind.server,
      'The proxy answered with an unexpected response (HTTP $status). '
      'Check that the proxy address is correct and the proxy is running.',
    );
  }
}
