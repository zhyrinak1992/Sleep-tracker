import 'package:flutter_test/flutter_test.dart';
import 'package:sleep_tracker/data/yandex_smart_home_service.dart';

void main() {
  test('authorization codes accept opaque alphanumeric strings and punctuation', () {
    for (final value in ['Abc2xY9LongExample', '1234567', '  abc123XYZ  ', 'Abc-._~+/=9']) {
      expect(isYandexAuthorizationCodeValid(value), isTrue);
    }
    for (final value in ['', '   ', 'abc 123', 'abc\n123', 'a' * 4097, 'код']) {
      expect(isYandexAuthorizationCodeValid(value), isFalse);
    }
    final body = yandexCodeExchangeBody(clientId: 'test', deviceId: 'test-device',
      code: 'Abc2xY9LongExample', verifier: 'verifier');
    expect(body['code'], 'Abc2xY9LongExample');
  });


  test('PKCE S256 matches RFC 7636 and generates fresh verifiers', () async {
    expect(await yandexPkceChallenge('dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk'),
      'E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM');
    final a = newYandexPkceVerifier();
    final b = newYandexPkceVerifier();
    expect(a, matches(RegExp(r'^[A-Za-z0-9_-]{43}$')));
    expect(a, isNot(b));
  });
  test('authorization and token exchange use read-only PKCE without client secret', () {
    final uri = yandexAuthorizationUrl(clientId: 'test', deviceId: 'test-device', challenge: 'challenge');
    expect(uri.host, 'oauth.yandex.ru');
    expect(uri.path, '/authorize');
    expect(uri.queryParameters['scope'], 'iot:view');
    expect(uri.queryParameters['code_challenge_method'], 'S256');
    expect(uri.queryParameters['redirect_uri'], yandexVerificationRedirect);
    expect(uri.queryParameters.containsKey('client_secret'), isFalse);
    final body = yandexCodeExchangeBody(clientId: 'test', deviceId: 'test-device', code: '1234567', verifier: 'verifier');
    expect(body['grant_type'], 'authorization_code');
    expect(body['code_verifier'], 'verifier');
    expect(body.containsKey('client_secret'), isFalse);
    expect(yandexScopeIsReadOnly(null), isTrue);
    expect(yandexScopeIsReadOnly('iot:view'), isTrue);
    expect(yandexScopeIsReadOnly('iot:control'), isFalse);
    expect(yandexScopeIsReadOnly('iot:view iot:control'), isFalse);
  });
  test('wrong client secret is explained without exposing credentials', () {
    final message = yandexOAuthErrorMessage(400, 'invalid_client', 'Wrong client secret');
    expect(message, contains('Повторите подключение'));
    expect(message, isNot(contains('Wrong client secret')));
  });

  test('scope mismatch is explained in Russian without broadening permissions', () {
    final message = yandexOAuthErrorMessage(400, 'invalid_request', "Scope from POST does not match the client's one");
    expect(message, contains('iot:view'));
    expect(message, contains('invalid_scope'));
    expect(message, isNot(contains('iot:control')));
  });

  test('discards only an invalid_grant refresh token response', () {
    expect(
      shouldDiscardYandexRefreshToken(statusCode: 400, errorCode: 'invalid_grant'),
      isTrue,
    );
  });

  test('preserves credentials for client and request configuration errors', () {
    for (final error in ['invalid_client', 'invalid_request', 'unauthorized_client']) {
      expect(
        shouldDiscardYandexRefreshToken(statusCode: 400, errorCode: error),
        isFalse,
      );
    }
  });

  test('preserves credentials for rate limits and server failures', () {
    expect(shouldDiscardYandexRefreshToken(statusCode: 429, errorCode: 'rate_limit'), isFalse);
    expect(shouldDiscardYandexRefreshToken(statusCode: 500, errorCode: 'server_error'), isFalse);
    expect(shouldDiscardYandexRefreshToken(statusCode: 503, errorCode: null), isFalse);
  });
}