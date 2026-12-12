// وضع المحاكاة: بيرد زي راوتر ZTE من غير ما يكون في راوتر.
// بنستخدمه في الاختبارات وفي الشاشة عشان نقدر نجرّب التطبيق من غير شبكة.

import 'package:hasatelnet/models.dart';
import 'package:hasatelnet/router/parental.dart';
import 'package:hasatelnet/router/router_api.dart';

class MockRouter implements RouterApi {
  final List<RouterDevice> _devices = [
    const RouterDevice(name: 'realme-CST', mac: 'aa:3b:85:60:d8:56', ipv4: '192.168.1.8', ipv6: 'fe80::a83b:85ff:fe60:d856'),
    const RouterDevice(name: 'ghonim', mac: '02:26:04:5b:10:43', ipv4: '192.168.1.6', ipv6: 'fe80::2:26ff:fe04:5b10'),
    const RouterDevice(name: 'Samsung-A05', mac: '5c:aa:fd:1b:22:07', ipv4: '192.168.1.7'),
  ];
  final Set<String> _blocked = {};
  int calls = 0;

  @override
  Future<RouterProbe> probe() async {
    calls++;
    await Future<void>.delayed(const Duration(milliseconds: 250));
    return const RouterProbe(
      reachable: true,
      authed: true,
      message: 'متصل بالراوتر (وضع المحاكاة)',
      pages: ['/getpage.gch?pid=1002&nextpage=net_wlanstation_status_t.gch'],
      log: ['محاكاة: تسجيل الدخول نجح', 'محاكاة: لقينا صفحة الأجهزة'],
    );
  }

  @override
  Future<List<RouterDevice>> devices() async {
    calls++;
    await Future<void>.delayed(const Duration(milliseconds: 300));
    return _devices
        .map((d) => d.copyWith(blocked: _blocked.contains(d.mac)))
        .toList();
  }

  @override
  Future<BlockResult> setBlocked(String mac, bool blocked) async {
    calls++;
    await Future<void>.delayed(const Duration(milliseconds: 300));
    if (blocked) {
      _blocked.add(mac);
    } else {
      _blocked.remove(mac);
    }
    return BlockResult(
      requested: true,
      confirmed: true,
      message: blocked ? 'اتحظر في المحاكاة' : 'اتشال الحظر في المحاكاة',
      log: ['محاكاة: $mac', blocked ? 'اتضاف للقائمة السودا' : 'اتشال من القائمة السودا'],
    );
  }

  @override
  Future<BlockResult> setBan(BanRequest request) async {
    calls++;
    await Future<void>.delayed(const Duration(milliseconds: 250));
    if (request.ban) {
      _blocked.add(request.mac);
    } else {
      _blocked.remove(request.mac);
    }
    return BlockResult(
      requested: true,
      confirmed: true,
      message: request.ban
          ? 'اتحظر ${request.daysLabel} · ${request.timeLabel} (محاكاة)'
          : 'اتشال الحظر (محاكاة)',
      log: ['محاكاة: ${request.mac}', 'محاكاة: ${request.daysLabel} ${request.timeLabel}'],
    );
  }

  @override
  void dispose() {}
}
