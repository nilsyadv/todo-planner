import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// Address of the mail relay (the planner proxy in `server/`) baked into the
/// build: `--dart-define=PLANNER_PROXY_URL=https://planner.example.com`.
const mailRelayUrl = String.fromEnvironment('PLANNER_PROXY_URL');

/// The proxy's access token, if it uses one:
/// `--dart-define=MAIL_RELAY_TOKEN=...`. It can be read out of the app, which
/// is why the server also limits mails per address and per IP.
const mailRelayToken = String.fromEnvironment('MAIL_RELAY_TOKEN');

/// Direct sending (no server): the Resend API key and sender, baked into the
/// build with `--dart-define` or `--dart-define-from-file=dart_defines.json`.
/// See docs/sign-in-setup.md for the risk of a key inside an app.
const mailApiKey = String.fromEnvironment('MAIL_API_KEY');
const mailFrom = String.fromEnvironment('MAIL_FROM');
const mailApiUrl = String.fromEnvironment(
  'MAIL_API_URL',
  defaultValue: 'https://api.resend.com/emails',
);
const mailAppName = String.fromEnvironment(
  'MAIL_APP_NAME',
  defaultValue: 'TODO Planner',
);

enum MailOutcome {
  /// Handed to the mail service.
  sent,

  /// This build or server has no mail service set up.
  notConfigured,

  /// The service could not be reached or refused.
  failed,
}

class MailResult {
  const MailResult(this.outcome, [this.message]);

  final MailOutcome outcome;
  final String? message;
}

/// Sends the temporary password by email. A seam: tests use a fake.
abstract interface class PasswordResetMailer {
  Future<MailResult> send({
    required String email,
    required String tempPassword,
    required int validMinutes,
  });
}

class HttpPasswordResetMailer implements PasswordResetMailer {
  HttpPasswordResetMailer(
    this._client, {
    String? baseUrl,
    String? token,
    this.timeout = const Duration(seconds: 20),
  }) : _baseUrl = (baseUrl ?? mailRelayUrl).trim(),
       _token = (token ?? mailRelayToken).trim();

  final http.Client _client;
  final String _baseUrl;
  final String _token;
  final Duration timeout;

  @override
  Future<MailResult> send({
    required String email,
    required String tempPassword,
    required int validMinutes,
  }) async {
    if (_baseUrl.isEmpty) return const MailResult(MailOutcome.notConfigured);
    final base = _baseUrl.replaceAll(RegExp(r'/+$'), '');
    try {
      final r = await _client
          .post(
            Uri.parse('$base/v1/mail/reset'),
            headers: {
              'content-type': 'application/json',
              if (_token.isNotEmpty) 'x-proxy-token': _token,
            },
            body: jsonEncode({
              'email': email,
              'tempPassword': tempPassword,
              'validMinutes': validMinutes,
            }),
          )
          .timeout(timeout);
      if (r.statusCode == 200) return const MailResult(MailOutcome.sent);
      final code = _code(r.body);
      if (r.statusCode == 503 || code == 'mail_not_configured') {
        return const MailResult(MailOutcome.notConfigured);
      }
      return MailResult(MailOutcome.failed, switch (r.statusCode) {
        429 => 'Too many reset emails for this address. Try again later.',
        401 => 'The mail service did not accept this app.',
        _ => 'The email could not be sent (${r.statusCode}).',
      });
    } on TimeoutException {
      return const MailResult(
        MailOutcome.failed,
        'The mail service took too long. Try again.',
      );
    } catch (_) {
      return const MailResult(
        MailOutcome.failed,
        'Could not reach the mail service. Check your connection.',
      );
    }
  }

  String? _code(String body) {
    try {
      return (jsonDecode(body) as Map)['error']?['code'] as String?;
    } catch (_) {
      return null;
    }
  }
}

/// Remembers when reset mails were sent, so one address cannot be flooded.
abstract interface class MailRateStore {
  Future<List<DateTime>> sentTimes(String email);
  Future<void> save(String email, List<DateTime> times);
}

class PrefsMailRateStore implements MailRateStore {
  String _key(String email) => 'mail.reset.${email.toLowerCase()}';

  @override
  Future<List<DateTime>> sentTimes(String email) async {
    try {
      final p = await SharedPreferences.getInstance();
      return [
        for (final ms in p.getStringList(_key(email)) ?? const <String>[])
          if (int.tryParse(ms) != null)
            DateTime.fromMillisecondsSinceEpoch(int.parse(ms)),
      ];
    } catch (_) {
      return const [];
    }
  }

  @override
  Future<void> save(String email, List<DateTime> times) async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setStringList(_key(email), [
        for (final t in times) '${t.millisecondsSinceEpoch}',
      ]);
    } catch (_) {}
  }
}

/// Sends the mail straight from the app through the Resend HTTP API: no
/// server to host. The key is part of the app, so anyone who unpacks it could
/// send mail as you (within the service's own limits). Mitigations here:
/// a fixed message, 3 mails per address per hour, and the key should be a
/// "sending access" key you can revoke.
class DirectResendMailer implements PasswordResetMailer {
  DirectResendMailer(
    this._client, {
    String? apiKey,
    String? from,
    String? url,
    String? appName,
    MailRateStore? rates,
    DateTime Function()? clock,
    this.perAddressPerHour = 3,
    this.timeout = const Duration(seconds: 20),
  }) : _apiKey = (apiKey ?? mailApiKey).trim(),
       _from = (from ?? mailFrom).trim(),
       _url = (url ?? mailApiUrl).trim(),
       _appName = appName ?? mailAppName,
       _rates = rates ?? PrefsMailRateStore(),
       _now = clock ?? DateTime.now;

  final http.Client _client;
  final String _apiKey;
  final String _from;
  final String _url;
  final String _appName;
  final MailRateStore _rates;
  final DateTime Function() _now;
  final int perAddressPerHour;
  final Duration timeout;

  /// True when this build has what it needs.
  bool get isConfigured => _apiKey.isNotEmpty && _from.isNotEmpty;

  @override
  Future<MailResult> send({
    required String email,
    required String tempPassword,
    required int validMinutes,
  }) async {
    if (!isConfigured) return const MailResult(MailOutcome.notConfigured);

    final now = _now();
    final recent = [
      for (final t in await _rates.sentTimes(email))
        if (now.difference(t) < const Duration(hours: 1)) t,
    ];
    if (recent.length >= perAddressPerHour) {
      return const MailResult(
        MailOutcome.failed,
        'Too many reset emails for this address. Try again in an hour.',
      );
    }

    final name = _appName;
    try {
      final r = await _client
          .post(
            Uri.parse(_url),
            headers: {
              'authorization': 'Bearer $_apiKey',
              'content-type': 'application/json',
            },
            body: jsonEncode({
              'from': _from,
              'to': [email],
              'subject': '$name: your temporary password',
              'text':
                  'Hello,\n\nSomeone (hopefully you) asked to reset the '
                  'password of your $name account.\n\n'
                  'Your temporary password: $tempPassword\n\n'
                  'It works for $validMinutes minutes. Log in with it, and the '
                  'app will ask you to choose a new password straight away.\n\n'
                  'If you did not ask for this, ignore this email: your '
                  'current password still works.\n',
              'html':
                  '<p>Hello,</p><p>Someone (hopefully you) asked to reset the '
                  'password of your <b>$name</b> account.</p>'
                  '<p>Your temporary password:</p>'
                  '<p style="font-size:22px;font-family:monospace;'
                  'letter-spacing:2px"><b>$tempPassword</b></p>'
                  '<p>It works for $validMinutes minutes. Log in with it, and '
                  'the app will ask you to choose a new password straight '
                  'away.</p><p style="color:#666">If you did not ask for this, '
                  'ignore this email: your current password still works.</p>',
            }),
          )
          .timeout(timeout);
      if (r.statusCode >= 200 && r.statusCode < 300) {
        await _rates.save(email, [...recent, now]);
        return const MailResult(MailOutcome.sent);
      }
      return MailResult(MailOutcome.failed, switch (r.statusCode) {
        401 || 403 =>
          'The mail service refused the key or the sender address. '
              'Check MAIL_API_KEY and that MAIL_FROM is on a verified domain '
              '(or use onboarding@resend.dev to your own address).',
        422 => 'The mail service did not accept this address.',
        429 => 'The mail service is busy. Try again in a minute.',
        _ => 'The email could not be sent (${r.statusCode}).',
      });
    } on TimeoutException {
      return const MailResult(
        MailOutcome.failed,
        'The mail service took too long. Try again.',
      );
    } catch (_) {
      return const MailResult(
        MailOutcome.failed,
        'Could not reach the mail service. Check your connection.',
      );
    }
  }
}
