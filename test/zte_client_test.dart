import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hasatelnet/models.dart';
import 'package:hasatelnet/router/router_api.dart';
import 'package:hasatelnet/router/zte_client.dart';

/// راوتر وهمي بيرد زي ZTE: Digest auth، صفحة أجهزة، وصفحة Access Control بفورم.
class FakeRouter {
  late HttpServer _server;
  final Set<String> blocked = {};
  int get port => _server.port;

  static const String deviceTable = '''
<table>
<tr><th>Name</th><th>MAC Address</th><th>IPv4 Address</th><th>IPv6 Address</th></tr>
<tr><td>realme-CST</td><td>aa:3b:85:60:d8:56</td><td>192.168.1.8</td><td>fe80::a83b:85ff:fe60:d856</td></tr>
<tr><td>ghonim</td><td>02:26:04:5b:10:43</td><td>192.168.1.6</td><td>fe80::2:26ff:fe04:5b10</td></tr>
</table>''';

  Future<void> start() async {
    _server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    _server.listen(_handle);
  }

  Future<void> stop() => _server.close(force: true);

  Future<void> _handle(HttpRequest req) async {
    final auth = req.headers.value('authorization');
    if (auth == null || !auth.startsWith('Digest ') || !auth.contains('response="')) {
      req.response.statusCode = 401;
      req.response.headers.set('www-authenticate', 'Digest realm="ZTE", nonce="abc123", qop="auth"');
      await req.response.close();
      return;
    }
    final path = req.uri.toString();
    if (req.method == 'POST' && path.contains('access')) {
      final body = await utf8.decoder.bind(req).join();
      final params = Uri.splitQueryString(body);
      final mac = (params['MACAddress'] ?? '').toLowerCase();
      final enable = params['Enable'];
      if (mac.isNotEmpty) {
        if (enable == '0') {
          blocked.remove(mac);
        } else {
          blocked.add(mac);
        }
      }
      req.response.write('{"ok":true}');
      await req.response.close();
      return;
    }
    if (path.contains('station') || path.contains('client') || path.contains('host')) {
      req.response.write('<html><body>$deviceTable</body></html>');
    } else if (path.contains('access') || path.contains('filter')) {
      final rows = blocked.map((m) => '<tr><td>$m</td><td>blocked</td></tr>').join();
      req.response.write('''
<html><body>
<table>$rows</table>
<form action="/cgi-bin/access" method="post">
  <input type="hidden" name="token" value="99">
  <input name="MACAddress" value="">
  <input type="checkbox" name="Enable" checked value="1">
</form>
</body></html>''');
    } else {
      req.response.write('''
<html><body>
<a href="/getpage.gch?pid=1002&nextpage=net_wlanstation_status_t.gch">WLAN Devices</a>
<a href="/getpage.gch?pid=1002&nextpage=net_wlan_access_t.gch">Access Control</a>
</body></html>''');
    }
    await req.response.close();
  }
}

void main() {
  late FakeRouter router;
  late ZteRouterClient client;

  setUp(() async {
    router = FakeRouter();
    await router.start();
    client = ZteRouterClient(RouterConfig(host: '127.0.0.1:${router.port}', user: 'admin', pass: 'sticker'));
  });

  tearDown(() async {
    client.dispose();
    await router.stop();
  });

  test('بيدخل بالـ Digest ويقرا الأجهزة من صفحة الراوتر', () async {
    final probe = await client.probe();
    expect(probe.reachable, isTrue);
    expect(probe.authed, isTrue);

    final devices = await client.devices();
    expect(devices.length, 2);
    expect(devices.map((d) => d.name), containsAll(['realme-CST', 'ghonim']));
    expect(devices.firstWhere((d) => d.name == 'ghonim').mac, '02:26:04:5b:10:43');
  });

  test('بيحظر جهاز وبيتأكد إنه في القائمة السودا', () async {
    final result = await client.setBlocked('aa:3b:85:60:d8:56', true);
    expect(result.requested, isTrue);
    expect(result.confirmed, isTrue, reason: result.log.join(' | '));
    expect(router.blocked, contains('aa:3b:85:60:d8:56'));

    final devices = await client.devices();
    expect(devices.firstWhere((d) => d.mac == 'aa:3b:85:60:d8:56').blocked, isTrue);
  });

  test('بيرجّع جهاز محظور للشبكة', () async {
    await client.setBlocked('aa:3b:85:60:d8:56', true);
    final back = await client.setBlocked('aa:3b:85:60:d8:56', false);
    expect(back.confirmed, isTrue, reason: back.log.join(' | '));
    expect(router.blocked, isEmpty);
  });

  test('لما الراوتر مش بيرد بنرجّع رسالة واضحة', () async {
    final dead = ZteRouterClient(RouterConfig(host: '127.0.0.1:1', user: 'admin', pass: 'x'));
    final probe = await dead.probe();
    expect(probe.reachable, isFalse);
    expect(probe.message, isNotEmpty);
    dead.dispose();
  });
}
