// عميل راوتر ZTE ZXHN H188A (اتصالات).
//
// الراوتر بيحمي صفحاته بجلسة دخول (فورم بيدّي كوكي) أو بـ Digest، وصفحة
// الأجهزة (WLAN Client Status / Local Network) مش مضمونة الاسم من نسخة لنسخة.
// فالعملية: نسجّل دخول، نقرا الصفحة الرئيسية والملفات اللي فيها، نجمع كل
// المسارات المحتملة، ونجربها واحد واحد لحد ما نلاقي جدول فيه ماكات.
// كل محاولة بتتسجل في lastLog عشان لو فشلنا نقدر نبعت تقرير بكل اللي اتجرب.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:hasatelnet/models.dart';
import 'package:hasatelnet/router/http_session.dart';
import 'package:hasatelnet/router/parental.dart';
import 'package:hasatelnet/router/router_api.dart';
import 'package:hasatelnet/router/zte_parse.dart';
import 'package:http/http.dart' as http;

const Duration kRouterTimeout = Duration(seconds: 8);

const List<String> kKnownDevicePages = [
  '/getpage.gch?pid=1002&nextpage=net_wlanstation_status_t.gch',
  '/getpage.gch?pid=1002&nextpage=net_lan_client_status_t.gch',
  '/getpage.gch?pid=1002&nextpage=net_wlan_client_status_t.gch',
  '/getpage.gch?pid=1002&nextpage=net_host_list_t.gch',
  '/getpage.lua?pid=1002&nextpage=net_wlanstation_status_t.lua',
  '/getpage.lua?pid=1002&nextpage=net_lan_client_status_t.lua',
];

const List<String> kKnownBlockPages = [
  '/getpage.gch?pid=1002&nextpage=net_wlan_access_t.gch',
  '/getpage.gch?pid=1002&nextpage=net_access_control_t.gch',
  '/getpage.gch?pid=1002&nextpage=security_mac_filter_t.gch',
  '/getpage.gch?pid=1002&nextpage=net_firewall_macfilter_t.gch',
  '/getpage.lua?pid=1002&nextpage=net_wlan_access_t.lua',
];

const List<String> kKnownParentalPages = [
  '/getpage.gch?pid=1002&nextpage=net_parental_control_t.gch',
  '/getpage.gch?pid=1002&nextpage=security_parental_control_t.gch',
  '/getpage.gch?pid=1002&nextpage=net_parent_ctrl_t.gch',
  '/getpage.lua?pid=1002&nextpage=net_parental_control_t.lua',
];

/// أسماء صفحات (tags) معروفة في نسخ ZTE الحديثة، بتتجاب بـ ?_type=menuData&_tag=…
const List<String> kDeviceTags = [
  'wlan_station_status_lua.lua',
  'lan_client_status_lua.lua',
  'wlan_station_lua.lua',
  'station_status_lua.lua',
  'eth_client_status_lua.lua',
  'accessdev_black_list_lua.lua',
  'net_wlanstation_status_t.gch',
];

class ZteRouterClient implements RouterApi {
  ZteRouterClient(this.config, {HttpSession? session, http.Client? client})
      : _session = session ??
            HttpSession(user: config.user, pass: config.pass, client: client);

  final RouterConfig config;
  final HttpSession _session;
  final List<String> lastLog = [];

  bool _loggedIn = false;
  String? _loginMode;
  String? _devicePage;
  List<String> _devicePages = [];
  List<String> _blockPages = [];
  List<String> _parentalPages = [];

  String get _base => 'http://${config.host}';

  String _abs(String link) {
    final l = link.trim();
    if (l.startsWith('http')) return l;
    if (l.startsWith('/')) return '$_base$l';
    return '$_base/$l';
  }

  String _encodePassword(String mode) {
    switch (mode) {
      case 'base64':
        return base64Encode(utf8.encode(config.pass));
      case 'sha256':
        return sha256.convert(utf8.encode(config.pass)).toString();
      case 'md5':
        return md5.convert(utf8.encode(config.pass)).toString();
      default:
        return config.pass;
    }
  }

  Future<bool> _tryLogin(HtmlForm form, String mode, List<String> log) async {
    final body = <String, String>{};
    for (final f in form.fields) {
      final n = f.name.toLowerCase();
      if (n.contains('pass')) {
        body[f.name] = _encodePassword(mode);
      } else if (n.contains('user') || n.contains('account') || n.contains('loginname')) {
        body[f.name] = config.user;
      } else {
        body[f.name] = f.value;
      }
    }
    final action = form.action.trim().isEmpty ? '$_base/' : _abs(form.action);
    try {
      final res = await _session.post(action, form: body);
      final stillLogin = findLoginForm(res.body) != null;
      log.add('POST $action [$mode] → ${res.statusCode}${stillLogin ? " · لسه فورم دخول" : " · دخلنا"}');
      if (!stillLogin && res.statusCode < 400) return true;
    } catch (e) {
      log.add('POST $action [$mode] → خطأ: $e');
    }
    return false;
  }

  @override
  Future<RouterProbe> probe() async {
    final log = <String>[];
    try {
      var res = await _session.get('$_base/');
      log.add('GET / → ${res.statusCode} · ${res.body.length} حرف · ${_session.cookies.length} كوكي');
      var body = res.body;

      final loginForm = findLoginForm(body);
      if (loginForm != null) {
        log.add('فورم دخول بحقول: ${loginForm.fields.map((f) => f.name).join(", ")}');
        for (final mode in const ['plain', 'base64', 'sha256', 'md5']) {
          if (await _tryLogin(loginForm, mode, log)) {
            _loggedIn = true;
            _loginMode = mode;
            break;
          }
        }
        if (!_loggedIn) {
          return RouterProbe(
            reachable: true,
            authed: false,
            message: 'الراوتر بيرفض الدخول. اتأكد من اسم المستخدم وكلمة السر اللي على استيكر الراوتر.',
            log: log,
          );
        }
        res = await _session.get('$_base/');
        body = res.body;
        log.add('بعد الدخول: GET / → ${res.statusCode} · ${findLoginForm(body) == null ? "تمام" : "لسه فورم دخول"}');
      } else {
        _loggedIn = true;
        log.add('مفيش فورم دخول في الصفحة الرئيسية');
      }

      final links = findLinks(body);
      log.add('الصفحة الرئيسية فيها ${links.length} لينك');
      _devicePages = <String>{
        ...links.where(looksLikeDevicePage).map(_abs),
        ...kKnownDevicePages.map(_abs),
      }.toList();
      _blockPages = <String>{
        ...links.where(looksLikeBlockPage).map(_abs),
        ...kKnownBlockPages.map(_abs),
      }.toList();
      _parentalPages = <String>{
        ...links.where(looksLikeParentalPage).map(_abs),
        ...kKnownParentalPages.map(_abs),
      }.toList();

      return RouterProbe(
        reachable: true,
        authed: true,
        message: _loginMode == null
            ? 'متصل بالراوتر'
            : 'متصل بالراوتر (دخول: $_loginMode)',
        pages: _devicePages.take(8).toList(),
        log: log,
      );
    } on TimeoutException {
      log.add('انتهى الوقت وانا بستنى رد من ${config.host}');
      return RouterProbe(
        reachable: false,
        authed: false,
        message: 'الراوتر مش بيرد. اتأكد إنك على واي فاي البيت وإن العنوان ${config.host} صح.',
        log: log,
      );
    } on SocketException catch (e) {
      log.add('شبكة: ${e.message}');
      return RouterProbe(
        reachable: false,
        authed: false,
        message: 'مش قادر أوصل لـ ${config.host}. جرب تقفل بيانات الموبايل وتكون على واي فاي البيت.',
        log: log,
      );
    } catch (e) {
      log.add('خطأ: $e');
      return RouterProbe(
        reachable: false,
        authed: false,
        message: 'حصل خطأ وانا بجرب الراوتر: $e',
        log: log,
      );
    }
  }

  Future<Set<String>> _fetchBlockedMacs(List<String> log) async {
    final macs = <String>{};
    for (final url in _blockPages.take(6)) {
      try {
        final res = await _session.get(url);
        if (res.statusCode != 200) continue;
        final found = parseMacList(res.body);
        if (found.isNotEmpty) {
          macs.addAll(found);
          log.add('قائمة الحظر $url → ${found.length} ماك');
          break;
        }
      } catch (_) {
        continue;
      }
    }
    return macs;
  }

  /// بيجرب صفحة واحدة ويحلل أي أجهزة فيها. بيرجع null لو مفيش.
  Future<List<RouterDevice>?> _tryDeviceUrl(String url, List<String> log, Set<String> blocked) async {
    try {
      final res = await _session.get(url);
      final parsed = parseDeviceTable(res.body, blockedMacs: blocked);
      var list = parsed.devices;
      if (list.isEmpty) {
        try {
          final json = jsonDecode(res.body);
          list = parseDevicesFromJson(json, blockedMacs: blocked);
        } catch (_) {}
      }
      final mark = list.isEmpty ? 'مفيش ماكات' : '${list.length} جهاز';
      log.add('GET $url → ${res.statusCode} · ${res.body.length} حرف · $mark');
      if (list.isEmpty && res.body.length < 400) {
        log.add('   ↳ ${snippet(res.body, 100)}');
      }
      return list.isEmpty ? null : list;
    } catch (e) {
      log.add('GET $url → خطأ: $e');
      return null;
    }
  }

  Future<List<String>> _collectTags(List<String> log) async {
    final tags = <String>{...kDeviceTags};
    try {
      final home = await _session.get('$_base/');
      for (final link in findLinks(home.body).where((l) => l.toLowerCase().endsWith('.js')).take(4)) {
        try {
          final js = await _session.get(_abs(link));
          if (js.statusCode != 200) continue;
          final found = extractMenuTags(js.body);
          tags.addAll(found);
          log.add('JS ${link} → ${found.length} اسم صفحة');
        } catch (_) {}
      }
    } catch (_) {}
    return tags.toList();
  }

  @override
  Future<List<RouterDevice>> devices() async {
    final log = <String>[];
    if (!_loggedIn) {
      final probeResult = await probe();
      log.addAll(probeResult.log);
      if (!probeResult.authed) {
        lastLog
          ..clear()
          ..addAll(log);
        throw RouterException(probeResult.message, log);
      }
    }

    final blocked = await _fetchBlockedMacs(log);
    final found = <String, RouterDevice>{};

    final candidates = <String>{
      if (_devicePage != null) _devicePage!,
      ..._devicePages,
      ...kKnownDevicePages.map(_abs),
    };

    for (final url in candidates) {
      final list = await _tryDeviceUrl(url, log, blocked);
      if (list != null) {
        for (final d in list) {
          found[d.mac] = d;
        }
        _devicePage = url;
        break;
      }
    }

    if (found.isEmpty) {
      // محاولة أخيرة: أسماء صفحات داخلية بنمط ?_type=menuData&_tag=…
      final tags = await _collectTags(log);
      for (final tag in tags) {
        final query = '$_base/?_type=menuData&_tag=$tag';
        final list = await _tryDeviceUrl(query, log, blocked);
        if (list != null) {
          for (final d in list) {
            found[d.mac] = d;
          }
          _devicePage = query;
          break;
        }
        try {
          final res = await _session.post('$_base/', form: {'_type': 'menuData', '_tag': tag});
          final parsed = parseDeviceTable(res.body, blockedMacs: blocked);
          log.add('POST / $tag → ${res.statusCode} · ${res.body.length} حرف · ${parsed.devices.isEmpty ? "مفيش ماكات" : "${parsed.devices.length} جهاز"}');
          if (parsed.devices.isNotEmpty) {
            for (final d in parsed.devices) {
              found[d.mac] = d;
            }
            break;
          }
        } catch (_) {}
      }
    }

    if (found.isEmpty) {
      // نحط لينكات الصفحة الرئيسية في التقرير: دي أهم حاجة عشان نعرف أسماء صفحات النسخة دي.
      try {
        final home = await _session.get('$_base/');
        final all = findLinks(home.body).take(25).toList();
        log.add('لينكات الصفحة الرئيسية (${all.length}): ${all.join(" , ")}');
      } catch (_) {}
    }

    lastLog
      ..clear()
      ..addAll(log);
    if (found.isEmpty) {
      throw RouterException(
        'وصلت للراوتر بس مش لاقي فيه قائمة الأجهزة. ابعت تقرير التشخيص عشان نظبط المسار الصح.',
        log,
      );
    }
    return found.values.toList();
  }

  Future<BlockResult> _postBlockForm(String path, String mac, bool blocked, List<String> log) async {
    final res = await _session.get(path);
    if (res.statusCode != 200) {
      log.add('GET $path → ${res.statusCode}');
      return const BlockResult(requested: false, confirmed: false, message: '', log: []);
    }
    var posted = false;
    for (final form in parseForms(res.body)) {
      final macField = form.fieldMatching(RegExp(r'mac|identity|client', caseSensitive: false));
      if (macField == null) continue;
      final action = form.action.trim().isEmpty ? path : _abs(form.action);
      final body = <String, String>{for (final f in form.fields) f.name: f.value};
      body[macField.name] = mac;
      for (final f in form.fields) {
        final n = f.name.toLowerCase();
        if (n.contains('enable') || n.contains('active') || n.contains('switch') || n.contains('status')) {
          body[f.name] = blocked ? '1' : '0';
        }
      }
      if (!body.keys.any((k) => k.toLowerCase().contains('add'))) body['Add'] = 'Add';
      try {
        final res2 = await _session.post(action, form: body);
        posted = true;
        log.add('POST $action → ${res2.statusCode}');
      } catch (e) {
        log.add('POST $action → خطأ: $e');
      }
    }
    return BlockResult(
      requested: posted,
      confirmed: false,
      message: posted ? 'اتعملت المحاولة' : '',
      log: const [],
    );
  }

  @override
  Future<BlockResult> setBlocked(String mac, bool blocked) async {
    final log = <String>[];
    final m = normalizeMac(mac);
    if (!_loggedIn) await probe();
    var posted = false;
    for (final path in <String>{..._blockPages, ...kKnownBlockPages.map(_abs)}) {
      try {
        final r = await _postBlockForm(path, m, blocked, log);
        if (r.requested) posted = true;
      } catch (e) {
        log.add('$path → خطأ: $e');
      }
    }
    if (!posted) {
      return BlockResult(
        requested: false,
        confirmed: false,
        message: 'مش لاقي صفحة الحظر في الراوتر ده. افتح صفحة الراوتر: Internet ← Security ← Parental Controls.',
        log: log,
      );
    }
    final after = await _fetchBlockedMacs(log);
    final confirmed = blocked ? after.contains(m) : !after.contains(m);
    return BlockResult(
      requested: true,
      confirmed: confirmed,
      message: confirmed
          ? (blocked ? 'اتحظر من الراوتر' : 'رجع للشبكة تاني')
          : 'بعتناه للراوتر بس مش قادر أتأكد. افتح صفحة الراوتر وشوف القائمة.',
      log: log,
    );
  }

  @override
  Future<BlockResult> setBan(BanRequest request) async {
    final log = <String>[];
    final mac = normalizeMac(request.mac);
    if (!_loggedIn) await probe();
    var posted = false;

    for (final path in <String>{..._parentalPages, ...kKnownParentalPages.map(_abs)}) {
      try {
        final res = await _session.get(path);
        if (res.statusCode != 200) {
          log.add('GET $path → ${res.statusCode}');
          continue;
        }
        for (final form in parseForms(res.body)) {
          final macField = form.fieldMatching(RegExp(r'mac|identity|client', caseSensitive: false));
          if (macField == null) continue;
          final action = form.action.trim().isEmpty ? path : _abs(form.action);
          final body = buildBanBody(form, request);
          final res2 = await _session.post(action, form: body);
          posted = true;
          log.add('POST $action → ${res2.statusCode}');
        }
        if (posted) break;
      } catch (e) {
        log.add('$path → خطأ: $e');
      }
    }

    if (!posted) {
      final fallback = await setBlocked(mac, request.ban);
      return BlockResult(
        requested: fallback.requested,
        confirmed: fallback.confirmed,
        message: fallback.requested
            ? fallback.message
            : 'مش لاقي صفحة تحكم الوالدين. جرّب الحظر العادي، أو افتح الراوتر: Internet ← Security ← Parental Controls.',
        log: [...log, ...fallback.log],
      );
    }

    final macs = <String>{};
    for (final path in <String>{..._parentalPages, ...kKnownParentalPages.map(_abs)}) {
      try {
        final res = await _session.get(path);
        if (res.statusCode != 200) continue;
        macs.addAll(parseMacList(res.body));
      } catch (_) {}
    }
    final confirmed = request.ban ? macs.contains(mac) : !macs.contains(mac);
    return BlockResult(
      requested: true,
      confirmed: confirmed,
      message: confirmed
          ? (request.ban
              ? 'اتحظر ${request.daysLabel} · ${request.timeLabel}'
              : 'اتشال الحظر عن الجهاز')
          : 'اتعملت المحاولة بس مش قادر أتأكد. افتح الراوتر: Internet ← Security ← Parental Controls.',
      log: log,
    );
  }

  @override
  void dispose() => _session.close();
}
