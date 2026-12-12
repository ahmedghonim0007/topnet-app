// التزامن على شبكة البيت: جهاز الأدمن بيفتح سيرفر صغير، وكل موبايل بيبعت
// استهلاكه عليه وياخد منه حصته. كله على الشبكة المحلية، من غير إنترنت.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

const int kLanHttpPort = 8788;
const int kLanUdpPort = 8790;

class LanHost {
  HttpServer? _server;
  RawDatagramSocket? _udp;
  String? _householdId;
  bool get running => _server != null;

  Future<void> start({
    required String householdId,
    required Map<String, dynamic> Function() snapshot,
    required void Function(Map<String, dynamic> report) onReport,
  }) async {
    await stop();
    _householdId = householdId;
    _server = await HttpServer.bind(InternetAddress.anyIPv4, kLanHttpPort, shared: true);
    _server!.listen((req) async {
      try {
        if (req.method == 'POST' && req.uri.path == '/api/report') {
          final body = await utf8.decoder.bind(req).join();
          final data = jsonDecode(body) as Map<String, dynamic>;
          if (data['householdId'] == _householdId) {
            onReport(data);
          }
          req.response.headers.contentType = ContentType.json;
          req.response.write(jsonEncode(snapshot()));
        } else if (req.uri.path == '/api/ping') {
          req.response.headers.contentType = ContentType.json;
          req.response.write(jsonEncode({
            'app': 'hasatelnet',
            'householdId': _householdId,
            'port': kLanHttpPort,
          }));
        } else {
          req.response.statusCode = 404;
        }
      } catch (_) {
        req.response.statusCode = 400;
      }
      await req.response.close();
    });

    try {
      _udp = await RawDatagramSocket.bind(InternetAddress.anyIPv4, kLanUdpPort);
      _udp!.broadcastEnabled = true;
      _udp!.listen((event) {
        if (event != RawSocketEvent.read) return;
        final dg = _udp!.receive();
        if (dg == null) return;
        final msg = utf8.decode(dg.data, allowMalformed: true);
        if (msg == 'HASAT?$_householdId') {
          final reply = utf8.encode('HASAT!$_householdId|$kLanHttpPort');
          _udp!.send(reply, dg.address, dg.port);
        }
      });
    } catch (_) {
      // لو البث مش متاح، الأعضاء يقدروا يكتبوا IP الأدمن بإيديهم.
    }
  }

  Future<void> stop() async {
    await _server?.close(force: true);
    _server = null;
    _udp?.close();
    _udp = null;
  }
}

class LanClient {
  /// بيدور على جهاز الأدمن بالبث على الشبكة المحلية.
  static Future<String?> discover(String householdId,
      {Duration timeout = const Duration(seconds: 3)}) async {
    RawDatagramSocket? socket;
    try {
      socket = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
      socket.broadcastEnabled = true;
      final found = Completer<String?>();
      final sub = socket.listen((event) {
        if (event != RawSocketEvent.read) return;
        final dg = socket!.receive();
        if (dg == null) return;
        final msg = utf8.decode(dg.data, allowMalformed: true);
        if (msg.startsWith('HASAT!') && msg.contains(householdId)) {
          if (!found.isCompleted) found.complete(dg.address.address);
        }
      });
      final payload = utf8.encode('HASAT?$householdId');
      for (var i = 0; i < 3; i++) {
        socket.send(payload, InternetAddress('255.255.255.255'), kLanUdpPort);
        await Future<void>.delayed(const Duration(milliseconds: 400));
        if (found.isCompleted) break;
      }
      final result = await found.future.timeout(timeout, onTimeout: () => null);
      await sub.cancel();
      return result;
    } catch (_) {
      return null;
    } finally {
      socket?.close();
    }
  }

  static Future<Map<String, dynamic>?> pushReport({
    required String host,
    required String householdId,
    required String accountId,
    required String name,
    required int usedBytes,
    int port = kLanHttpPort,
  }) async {
    try {
      final res = await http
          .post(
            Uri.parse('http://$host:$port/api/report'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'householdId': householdId,
              'accountId': accountId,
              'name': name,
              'usedBytes': usedBytes,
              'ts': DateTime.now().millisecondsSinceEpoch,
            }),
          )
          .timeout(const Duration(seconds: 5));
      if (res.statusCode != 200) return null;
      return jsonDecode(res.body) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }
}
