import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/data/services/ai/ai_address.dart';

void main() {
  test('only addresses that cannot leave the owner\'s network are private', () {
    const private = [
      'http://localhost:11434/v1',
      'http://127.0.0.1:11434',
      'http://10.1.2.3',
      'http://172.16.0.1',
      'http://172.31.255.1',
      'http://192.168.1.20:8080',
      'http://100.64.0.1',
      'http://169.254.1.1',
      'http://ollama:11434/v1',
      'http://mac.local',
      'http://host.docker.internal',
      'http://[::1]:11434',
      'http://[fd00::1]',
      'https://192.168.1.20',
    ];
    for (final raw in private) {
      expect(AiAddress.parse(raw)?.isPrivate, isTrue, reason: raw);
    }
    const public = [
      'https://openrouter.ai/api/v1',
      'https://172.32.0.1',
      'https://100.128.0.1',
      'https://192.169.1.1',
      'https://localhost.example.com',
      'https://10.0.0.1.example.com',
      'https://[2606:4700::1]',
    ];
    for (final raw in public) {
      expect(AiAddress.parse(raw)?.isPrivate, isFalse, reason: raw);
    }
  });

  test('the host keeps the port that was typed', () {
    expect(AiAddress.parse('http://10.0.0.2:8080/v1')?.host, '10.0.0.2:8080');
    expect(AiAddress.parse('https://openrouter.ai/v1')?.host, 'openrouter.ai');
  });

  test('plain http, no scheme and a login in the address are refused', () {
    for (final raw in [
      '',
      'openrouter.ai/api/v1',
      'http://openrouter.ai/api/v1',
      'ftp://192.168.1.1',
      'https://',
      'https://me:secret@example.com',
      'https://exa mple.com',
    ]) {
      expect(AiAddress.parse(raw), isNull, reason: raw);
    }
  });

  test('a trailing slash is the same address', () {
    expect(AiAddress.same('https://a.com/v1', ' https://a.com/v1/ '), isTrue);
    expect(AiAddress.same('https://a.com/v1', 'https://a.com/v2'), isFalse);
  });
}
