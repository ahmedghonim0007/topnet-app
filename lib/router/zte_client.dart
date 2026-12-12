// عميل راوتر ZTE ZXHN H188A (اتصالات).
//
// الراوتر بيحمي صفحاته بـ Digest auth (وبعض النسخ بـ Basic)، وبيقدّم قائمة
// الأجهزة في صفحة WLAN/LAN Client Status. الصفحات مش مضمونة الأسماء من نسخة
// لنسخة، فالعملية: نجرب مسارات معروفة، ونقرا لينكات الصفحة الرئيسية، ونحلل أي
// جدول فيه ماك. لو معرفناش نوصل، بنرجّع رسالة فيها اللي اتجرب بالظبط.

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:hasatelnet/models.dart';
import 'package:hasatelnet/router/parental.dart';
import 'package:hasatelnet/router/router_api.dart';
import 'package:hasatelnet/router/zte_parse.dart';
import 'package:http/http.dart' as http;

const Duration kRouterTimeout = Duration(seconds: 7);

/// مسارات معروفة في راوترات ZTE. بنجربها بالترتيب.
const List<String> kKnownDevicePages = [
  '/getpage.gch?pid=1002&nextpage=net_wlanstation_status_t.gch',
  '/getpage.gch?pid=1002&nextpage=net_lan_client_status_t.gch',
  '/getpage.lua?pid=1002&nextpage=net_wlanstation_status_t.lua',
  '/getpage.lua?pid=1002&nextpage=net_lan_client_status_t.lua',
  '/getpage.gch?pid=1002&nextpage=net_wlan_client_status_t.gch',
  '/getpage.gch?pid=1002&nextpage=net_host_list_t.gch',
];

/// صفحات تحكم الوالدين (Parental Controls) في راوترات ZTE.
const List<String> kKnownParentalPages = [
  '/getpage.gch?pid=1002&nextpage=net_parental_control_t.gch',
  '/getpage.gch?pid=1002&nextpage=security_parental_control_t.gch',
  '/getpage.gch?pid=1002&nextpage=net_parent_ctrl_t.gch',
  '/getpage.lua?pid=1002&nextpage=net_parental_control_t.lua',
  '/getpage.gch?pid=1002&nextpage=sec_parental_control_t.gch',
];

const List<String> kKnownBlockPages = [
  '/getpage.gch?pid=1002&nextpage=net_wlan_access_t.gch',
  '/getpage.gch?pid=1002&nextpage=net_access_control_t.gch',
  '/getpage.gch?pid=1002&nextpage=security_mac_filter_t.gch',
  '/getpage.gch?pid=1002&nextpage=net_firewall_macfilter_t.gch',
  '/getpage.lua?pid=1002&nextpage=net_wlan_access_t.lua',
];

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
    response = md5.convert(utf8.encode('$ha1:${challenge.nonce}:$ncHex:$cnonce:auth:$ha2')).toString();
    buf.write(', response="$response", qop=auth, nc=$ncHex, cnonce="$cnonce"');
  } else {
    response = md5.convert(utf8.encode('$ha1:${challenge.nonce}:$ha2')).toString();
    buf.write(', response="$response"');
  }
  if (challenge.opaque != null) buf.write(', opaque="${challenge.opaque}"');
  if (challenge.algorithm != null) buf.write(', algorithm=${challenge.algorithm}');
  return buf.toString();
}

class ZteRouterClient implements RouterApi {
  final RouterConfig config;
  final http.Client _client;
  final List<String> lastLog = [];
  DigestChallenge? _challenge;
  int _nc = 0;
  List<String> _devicePages = [];
  List<String> _blockPages = [];
  List<String> _parentalPages = [];

  ZteRouterClient(this.config, {http.Client? client}) : _client = client ?? http.Client();

  String get _base => 'http://${config.host}';

  Uri _uri(String path) => Uri.parse('$_base${path.startsWith('/') ? path : '/$path'}');

  String _authHeader(String method, String uri) {
    final ch = _challenge;
    if (ch == null) return '';
    if (ch.scheme == 'basic') {
      return 'Basic ${base64Encode(utf8.encode('${config.user}:${config.pass}'))}';
    }
    _nc++;
    final rnd = Random();
    final cnonce = List.generate(8, (_) => rnd.nextInt(16).toRadixString(16)).join();
    return digestAuthHeader(
      method: method,
      uri: uri,
      user: config.user,
      pass: config.pass,
      challenge: ch,
      nc: _nc,
      cnonce: cnonce,
    );
  }

  Future<http.Response> _send(String method, String path, {Map<String, String>? form}) async {
    final uri = _uri(path);
    final pathAndQuery = uri.hasQuery ? '${uri.path}?${uri.query}' : uri.path;
    final headers = <String, String>{
      'Referer': '$_base/',
      'User-Agent': 'Mozilla/5.0 (Linux; Android 14) HasatElNet/1.0',
      'Accept': '*/*',
    };
    if (_challenge != null) {
      headers['Authorization'] = _authHeader(method, pathAndQuery);
    }
    Future<http.Response> doCall() {
      if (method == 'POST') {
        final h = Map<String, String>.from(headers)
          ..['Content-Type'] = 'application/x-www-form-urlencoded';
        return _client.post(uri, headers: h, body: form ?? const {}).timeout(kRouterTimeout);
      }
      return _client.get(uri, headers: headers).timeout(kRouterTimeout);
    }

    var res = await doCall();
    if (res.statusCode == 401) {
      final ch = DigestChallenge.parse(res.headers['www-authenticate']);
      if (ch == null) {
        throw RouterException('الراوتر طلب تسجيل دخول بطريقة مش مفهومة');
      }
      _challenge = ch;
      _nc = 0;
      headers['Authorization'] = _authHeader(method, pathAndQuery);
      res = await doCall();
    }
    return res;
  }

  Object? _tryJson(String body) {
    final t = body.trim();
    if (!(t.startsWith('{') || t.startsWith('['))) return null;
    try {
      return jsonDecode(t);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<RouterProbe> probe() async {
    final logList = <String>[];
    try {
      final res = await _send('GET', '/');
      logList.add('GET / → ${res.statusCode}');
      if (res.statusCode != 200) {
        return RouterProbe(
          reachable: true,
          authed: false,
          message: 'الراوتر رد بكود ${res.statusCode}. اتأكد من اسم المستخدم والباسورد.',
          log: logList,
        );
      }
      final links = findLinks(res.body);
      _devicePages = links.where(looksLikeDevicePage).take(8).toList();
      _blockPages = links.where(looksLikeBlockPage).take(8).toList();
      _parentalPages = links.where(looksLikeParentalPage).take(8).toList();
      logList.add('لقينا ${links.length} لينك، منهم ${_devicePages.length} صفحة أجهزة و${_blockPages.length} صفحة حظر');
      return RouterProbe(
        reachable: true,
        authed: true,
        message: 'متصل بالراوتر',
        pages: _devicePages,
        log: logList,
      );
    } on TimeoutException {
      logList.add('انتهى الوقت وانا بستنى رد من ${config.host}');
      return RouterProbe(
        reachable: false,
        authed: false,
        message: 'الراوتر مش بيرد. اتأكد إنك على واي فاي البيت وإن العنوان ${config.host} صح.',
        log: logList,
      );
    } on SocketException catch (e) {
      logList.add('شبكة: ${e.message}');
      return RouterProbe(
        reachable: false,
        authed: false,
        message: 'مش قادر أوصل لـ ${config.host}. جرب تقفل بيانات الموبايل وتكون على واي فاي البيت.',
        log: logList,
      );
    } catch (e) {
      logList.add('خطأ: $e');
      return RouterProbe(
        reachable: false,
        authed: false,
        message: 'حصل خطأ وانا بجرب الراوتر: $e',
        log: logList,
      );
    }
  }

  Future<Set<String>> _fetchBlockedMacs(List<String> logList) async {
    final macs = <String>{};
    final candidates = <String>{...kKnownBlockPages, ..._blockPages};
    for (final path in candidates) {
      try {
        final res = await _send('GET', path);
        if (res.statusCode != 200) continue;
        final found = parseMacList(res.body);
        if (found.isNotEmpty) {
          macs.addAll(found);
          if (!_blockPages.contains(path)) _blockPages = [..._blockPages, path];
          logList.add('قائمة الحظر: $path → ${found.length} ماك');
          break;
        }
      } catch (_) {
        continue;
      }
    }
    return macs;
  }

  @override
  Future<List<RouterDevice>> devices() async {
    final logList = <String>[];
    final blocked = await _fetchBlockedMacs(logList);
    final found = <String, RouterDevice>{};
    final candidates = <String>{..._devicePages, ...kKnownDevicePages};

    Future<bool> tryPath(String path) async {
      try {
        final res = await _send('GET', path);
        if (res.statusCode != 200) {
          logList.add('$path → ${res.statusCode}');
          return false;
        }
        final parsed = parseDeviceTable(res.body, blockedMacs: blocked);
        var list = parsed.devices;
        if (list.isEmpty) {
          final json = _tryJson(res.body);
          if (json != null) {
            list = parseDevicesFromJson(json, blockedMacs: blocked);
          }
        }
        if (list.isEmpty) {
          logList.add('$path → صفحة من غير أجهزة');
          return false;
        }
        for (final d in list) {
          found[d.mac] = d;
        }
        logList.add('$path → ${list.length} جهاز');
        if (!_devicePages.contains(path)) _devicePages = [..._devicePages, path];
        return true;
      } catch (e) {
        logList.add('$path → خطأ: $e');
        return false;
      }
    }

    for (final path in candidates) {
      if (await tryPath(path)) break;
    }

    if (found.isEmpty) {
      // محاولة أخيرة: نقرا الصفحة الرئيسية ونمشي على أي لينك فيه جدول أجهزة.
      try {
        final home = await _send('GET', '/');
        final links = findLinks(home.body).where(looksLikeDevicePage).take(8);
        for (final l in links) {
          if (await tryPath(l)) break;
        }
      } catch (_) {}
    }

    lastLog
      ..clear()
      ..addAll(logList);
    if (found.isEmpty) {
      throw RouterException(
        'وصلت للراوتر بس مش لاقي فيه قائمة الأجهزة. جرّب تفتح صفحة الراوتر وتشوف تاب Local Network.',
        logList,
      );
    }
    return found.values.toList();
  }

  @override
  Future<BlockResult> setBlocked(String mac, bool blocked) async {
    final logList = <String>[];
    final m = normalizeMac(mac);
    var posted = false;
    final candidates = <String>{..._blockPages, ...kKnownBlockPages};

    for (final path in candidates) {
      http.Response res;
      try {
        res = await _send('GET', path);
      } catch (e) {
        logList.add('$path → خطأ: $e');
        continue;
      }
      if (res.statusCode != 200) {
        logList.add('$path → ${res.statusCode}');
        continue;
      }
      final forms = parseForms(res.body);
      for (final form in forms) {
        final macField = form.fieldMatching(RegExp(r'mac', caseSensitive: false));
        if (macField == null) continue;
        final action = form.action.trim().isEmpty ? path : form.action.trim();
        final body = <String, String>{};
        for (final f in form.fields) {
          body[f.name] = f.value;
        }
        body[macField.name] = m;
        for (final f in form.fields) {
          final n = f.name.toLowerCase();
          if (n.contains('enable') || n.contains('active') || n.contains('switch') || n.contains('status')) {
            body[f.name] = blocked ? '1' : '0';
          }
        }
        if (!body.keys.any((k) => k.toLowerCase().contains('add'))) {
          body['Add'] = 'Add';
        }
        try {
          final res2 = await _send('POST', action, form: body);
          posted = true;
          logList.add('POST $action → ${res2.statusCode}');
        } catch (e) {
          logList.add('POST $action → خطأ: $e');
        }
        if (!_blockPages.contains(path)) _blockPages = [..._blockPages, path];
      }
    }

    if (!posted) {
      return BlockResult(
        requested: false,
        confirmed: false,
        message: 'مش لاقي صفحة الحظر في الراوتر ده. افتح صفحة الراوتر بنفسك: Local Network ← WLAN ← WLAN Advanced ← Black List.',
        log: logList,
      );
    }

    final after = await _fetchBlockedMacs(logList);
    final confirmed = blocked ? after.contains(m) : !after.contains(m);
    return BlockResult(
      requested: true,
      confirmed: confirmed,
      message: confirmed
          ? (blocked ? 'اتحظر من الراوتر' : 'رجع للشبكة تاني')
          : 'بعتناه للراوتر بس مش قادر أتأكد إنه اتطبق. افتح صفحة الراوتر وشوف القائمة السودا.',
      log: logList,
    );
  }

  /// حظر نت جهاز بجدول أيام وساعات من صفحة تحكم الوالدين.
  /// لو الصفحة مش موجودة، بيرجع للقائمة السودا العادية.
  @override
  Future<BlockResult> setBan(BanRequest request) async {
    final logList = <String>[];
    final mac = normalizeMac(request.mac);
    final candidates = <String>{..._parentalPages, ...kKnownParentalPages};
    var posted = false;

    for (final path in candidates) {
      http.Response res;
      try {
        res = await _send('GET', path);
      } catch (e) {
        logList.add('$path → خطأ: $e');
        continue;
      }
      if (res.statusCode != 200) {
        logList.add('$path → ${res.statusCode}');
        continue;
      }
      final forms = parseForms(res.body);
      for (final form in forms) {
        final macField = form.fieldMatching(RegExp(r'mac|identity|client', caseSensitive: false));
        if (macField == null) continue;
        final action = form.action.trim().isEmpty ? path : form.action.trim();
        final body = buildBanBody(form, request);
        try {
          final res2 = await _send('POST', action, form: body);
          posted = true;
          logList.add('POST $action → ${res2.statusCode}');
        } catch (e) {
          logList.add('POST $action → خطأ: $e');
        }
        if (!_parentalPages.contains(path)) _parentalPages = [..._parentalPages, path];
      }
      if (posted) break;
    }

    if (!posted) {
      final fallback = await setBlocked(mac, request.ban);
      return BlockResult(
        requested: fallback.requested,
        confirmed: fallback.confirmed,
        message: fallback.requested
            ? fallback.message
            : 'مش لاقي صفحة تحكم الوالدين في الراوتر ده. جرّب الحظر العادي، أو افتح الراوتر: Internet ← Security ← Parental Controls.',
        log: [...logList, ...fallback.log],
      );
    }

    final macs = <String>{};
    for (final path in candidates) {
      try {
        final res = await _send('GET', path);
        if (res.statusCode != 200) continue;
        macs.addAll(parseMacList(res.body));
      } catch (_) {
        continue;
      }
    }
    final confirmed = request.ban ? macs.contains(mac) : !macs.contains(mac);
    return BlockResult(
      requested: true,
      confirmed: confirmed,
      message: confirmed
          ? (request.ban
              ? 'اتحظر ${request.daysLabel} · ${request.timeLabel}'
              : 'اتشال الحظر عن الجهاز')
          : 'اتعملت المحاولة بس مش قادر أتأكد. افتح صفحة الراوتر: Internet ← Security ← Parental Controls.',
      log: logList,
    );
  }

  @override
  void dispose() {
    _client.close();
  }
}
