import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hasatelnet/models.dart';
import 'package:hasatelnet/router/zte_client.dart';

/// راوتر وهمي بنمط ZTE الحديث: فورم دخول بياخد كوكي جلسة، وبعدها الصفحات بتفتح.
class SessionRouter {
  late HttpServer _server;
  final String passwordMode;
  final Set<String> blocked = {};
  String? _session;

  SessionRouter({this.passwordMode = 'plain'});

  int get port => _server.port;

  static const String deviceTable = '''
<table>
<tr><th>Name</th><th>MAC Address</th><th>IPv4 Address</th></tr>
<tr><td>realme-CST</td><td>aa:3b:85:60:d8:56</td><td>192.168.1.8</td></tr>
<tr><td>ghonim</td><td>02:26:04:5b:10:43</td><td>192.168.1.6</td></tr>
</table>''';

  static const String _loginPage = '''
<html><body>
<form action="/" method="post">
  <input type="hidden" name="frm_token" value="778899">
  <input name="Username" value="">
  <input type="password" name="Password" value="">
</form>
</body></html>''';

  Future<void> start() async {
    _server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    _server.listen(_handle);
  }

  Future<void> stop() => _server.close(force: true);

  bool _authed(HttpRequest req) {
    final cookie = req.headers.value('cookie') ?? '';
    return _session != null && cookie.contains('SESSIONID=$_session');
  }

  Future<void> _handle(HttpRequest req) async {
    final path = req.uri.path;
    if (req.method == 'POST' && path == '/') {
      final body = await utf8.decoder.bind(req).join();
      final params = Uri.splitQueryString(body);
      final sent = params['Password'] ?? '';
      final expected =
          passwordMode == 'base64' ? base64Encode(utf8.encode('sticker123')) : 'sticker123';
      if (params['Username'] == 'admin' && sent == expected) {
        _session = 'ok123';
        req.response.cookies.add(Cookie('SESSIONID', 'ok123')..path = '/');
        req.response
            .write('<html><body>مرحبا <a href="/cgi-bin/wlan_station">WLAN Client Status</a></body></html>');
      } else {
        req.response.write(_loginPage);
      }
      await req.response.close();
      return;
    }
    if (path == '/cgi-bin/wlan_station') {
      if (!_authed(req)) {
        req.response.statusCode = 403;
        req.response.write('forbidden');
      } else {
        req.response.write('<html><body>$deviceTable</body></html>');
      }
      await req.response.close();
      return;
    }
    if (_authed(req)) {
      req.response
          .write('<html><body>مرحبا <a href="/cgi-bin/wlan_station">WLAN Client Status</a></body></html>');
    } else {
      req.response.write(_loginPage);
    }
    await req.response.close();
  }
}

void main() {
  test('بيسجّل دخول بفورم الراوتر ويقرا الأجهزة بعد ما ياخد الكوكي', () async {
    final router = SessionRouter();
    await router.start();
    final client = ZteRouterClient(
        RouterConfig(host: '127.0.0.1:${router.port}', user: 'admin', pass: 'sticker123'));

    final probe = await client.probe();
    expect(probe.reachable, isTrue);
    expect(probe.authed, isTrue, reason: probe.log.join(' | '));

    final devices = await client.devices();
    expect(devices.length, 2);
    expect(devices.map((d) => d.name), containsAll(['realme-CST', 'ghonim']));

    client.dispose();
    await router.stop();
  });

  test('لو الراوتر بيطلب الباسورد base64 بيجربها لوحده', () async {
    final router = SessionRouter(passwordMode: 'base64');
    await router.start();
    final client = ZteRouterClient(
        RouterConfig(host: '127.0.0.1:${router.port}', user: 'admin', pass: 'sticker123'));

    final probe = await client.probe();
    expect(probe.authed, isTrue, reason: probe.log.join(' | '));
    expect(probe.message, contains('base64'));

    final devices = await client.devices();
    expect(devices.length, 2);

    client.dispose();
    await router.stop();
  });

  test('بيقرا لينك صفحة الأجهزة من الصفحة الرئيسية ويكتبه في التقرير', () async {
    final router = SessionRouter();
    await router.start();
    final client = ZteRouterClient(
        RouterConfig(host: '127.0.0.1:${router.port}', user: 'admin', pass: 'sticker123'));
    await client.probe();
    final devices = await client.devices();
    expect(devices.first.mac, 'aa:3b:85:60:d8:56');
    expect(client.lastLog.any((l) => l.contains('/cgi-bin/wlan_station')), isTrue);
    client.dispose();
    await router.stop();
  });
}
