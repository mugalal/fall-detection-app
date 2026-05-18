import 'dart:developer';
import 'dart:convert';
import 'package:http/http.dart' as http;

class TwilioService {
  static const String accountSid = String.fromEnvironment('TWILIO_ACCOUNT_SID');
  static const String authToken = String.fromEnvironment('TWILIO_AUTH_TOKEN');
  static const String fromPhone = String.fromEnvironment('TWILIO_PHONE_NUMBER');

  static const String _baseUrl = 'https://api.twilio.com/2010-04-01';

  Future<void> sendSms({required String to, required String body}) async {
    if (accountSid.isEmpty || authToken.isEmpty || fromPhone.isEmpty) {
      throw StateError(
        'Twilio credentials are not configured. Pass TWILIO_ACCOUNT_SID, '
        'TWILIO_AUTH_TOKEN, and TWILIO_PHONE_NUMBER with --dart-define.',
      );
    }

    final auth = base64Encode(utf8.encode('$accountSid:$authToken'));
    final uri = Uri.parse('$_baseUrl/Accounts/$accountSid/Messages.json');

    log('[TWILIO] POST $uri');
    log('[TWILIO] From: $fromPhone, To: $to');
    log('[TWILIO] Body: $body');

    try {
      final response = await http.post(
        uri,
        headers: {
          'Authorization': 'Basic $auth',
          'Content-Type': 'application/x-www-form-urlencoded',
        },
        body: {'From': fromPhone, 'To': to, 'Body': body},
      );

      log('[TWILIO] Status: ${response.statusCode}');
      log('[TWILIO] Response: ${response.body}');

      if (response.statusCode != 201) {
        throw Exception(
          'Twilio SMS failed (${response.statusCode}): ${response.body}',
        );
      }
    } catch (e) {
      log('[TWILIO] ERROR: $e');
      rethrow;
    }
  }
}
