// جلسة HTTP للراوتر: بتحافظ على الكوكيز (جلسة الدخول) وبتحل تحدي Digest
// لو الراوتر طلبه. كل طلب بيرجع معاه الكوكيز اللي الراوتر بعتها.

import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;

class DigestChallenge {
  final String scheme;
  final String realm;
  final String nonce;
  final String? qop;
  final String? opaque;
  final String? algorithm;

  const DigestChallenge({
    required this.scheme,
    required this.realm,
    required this.nonce,
    this.qop,
    this.opaque,
    this.algorithm,
  });

  static DigestChallenge? parse(String? header) {
    if (header == null || header.isEmpty) return null;
    final lower = header.toLowerCase();
    if (lower.startsWith('basic')) {
      return const DigestChallenge(scheme: 'basic', realm: '', nonce: '');
    }
    if (!lower.startsWith('digest')) return null;
    String? pick(String key) {
      final m = RegExp('$key\\s*=\\s*"([^"]*)"', caseSensitive: false).firstMatch(header);
      if (m != null) return m.group(1);
      final m2 = RegExp('$key\\s*=\\s*([^,\\s]+)', caseSensitive: false).firstMatch(header);
      return m2?.group(1);
    }

    return DigestChallenge(
      scheme: 'digest',
      realm: pick('realm') ?? '',
      nonce: pick('nonce') ?? '',
      qop: pick('qop'),
      opaque: pick('opaque'),
      algorithm: pick('algorithm'),
    );
  }
}

String digestAuthHeader({
  required String method,
  required String uri,
  required String user,
  required String pass,
  required DigestChallenge challenge,
  required int nc,
  required String cnonce,
}) {
  final ha1 = md5.convert(utf8.encode('$user:${challenge.realm}:$pass')).toString();
  final ha2 = md5.convert(utf8.encode('$method:$uri')).toString();
  final ncHex = nc.toRadixString(16).padLeft(8, '0');
  final qop = challenge.qop ?? '';
  final String response;
  final buf = StringBuffer('Digest username="$user", realm="${challenge.realm}", '
      'nonce="${challenge.nonce}", uri="$uri"');
  if (qop.contains('auth')) {
    response = md5
        .convert(utf8.encode('$ha1:${challenge.nonce}:$ncHex:$cnonce:auth:$ha2'))
        .toString();
    buf.write(', response="$response", qop=auth, nc=$ncHex, cnonce="$cnonce"');
  } else {
    response = md5.convert(utf8.encode('$ha1:${challenge.nonce}:$ha2')).toString();
    buf.write(', response="$response"');
  }
  if (challenge.opaque != null) buf.write(', opaque="${challenge.opaque}"');
  if (challenge.algorithm != null) buf.write(', algorithm=${challenge.algorithm}');
  return buf.toString();
}

class HttpSession {
  HttpSession({
    required this.user,
    required this.pass,
    this.timeout = const Duration(seconds: 8),
    http.Client? client,
  }) : _client = client ?? http.Client();

  final String user;
  final String pass;
  final Duration timeout;
  final http.Client _client;
  final Map<String, String> cookies = {};

  DigestChallenge? _challenge;
  int _nc = 0;

  String get cookieHeader => cookies.entries.map((e) => '${e.key}=${e.value}').join('; ');

  Map<String, String> _headers() => {
        'User-Agent': 'Mozilla/5.0 (Linux; Android 14) TopNet/1.0',
        'Accept': '*/*',
        if (cookies.isNotEmpty) 'Cookie': cookieHeader,
        if (_challenge != null) 'Authorization': _authHeader(),
      };

  String _authHeader() {
    final ch = _challenge!;
    if (ch.scheme == 'basic') {
      return 'Basic ${base64Encode(utf8.encode('$user:$pass'))}';
    }
    _nc++;
    final rnd = Random();
    final cnonce = List.generate(8, (_) => rnd.nextInt(16).toRadixString(16)).join();
    return digestAuthHeader(
      method: 'GET',
      uri: '/',
      user: user,
      pass: pass,
      challenge: ch,
      nc: _nc,
      cnonce: cnonce,
    );
  }

  void _absorbCookies(http.Response res) {
    final raw = res.headers['set-cookie'];
    if (raw == null || raw.isEmpty) return;
    for (final chunk in raw.split(RegExp(r',(?=[^;,]+=)'))) {
      final pair = chunk.split(';').first.trim();
      final idx = pair.indexOf('=');
      if (idx <= 0) continue;
      final name = pair.substring(0, idx).trim();
      final value = pair.substring(idx + 1).trim();
      if (value.isEmpty) {
        cookies.remove(name);
      } else {
        cookies[name] = value;
      }
    }
  }

  Future<http.Response> get(String url, {Map<String, String>? headers}) =>
      request('GET', url, headers: headers);

  Future<http.Response> post(String url,
          {Map<String, String>? form, Map<String, String>? headers}) =>
      request('POST', url, form: form, headers: headers);

  Future<http.Response> request(
    String method,
    String url, {
    Map<String, String>? form,
    Map<String, String>? headers,
  }) async {
    final uri = Uri.parse(url);
    Future<http.Response> send() {
      final h = {..._headers(), ...?headers};
      if (method == 'POST') {
        return _client
            .post(uri,
                headers: {...h, 'Content-Type': 'application/x-www-form-urlencoded'},
                body: form ?? const {})
            .timeout(timeout);
      }
      return _client.get(uri, headers: h).timeout(timeout);
    }

    var res = await send();
    _absorbCookies(res);
    if (res.statusCode == 401) {
      final ch = DigestChallenge.parse(res.headers['www-authenticate']);
      if (ch != null) {
        _challenge = ch;
        _nc = 0;
        res = await send();
        _absorbCookies(res);
      }
    }
    return res;
  }

  void close() => _client.close();
}
