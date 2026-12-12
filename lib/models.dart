// نماذج البيانات: البيت، الحساب، جهاز على الراوتر.

import 'package:hasatelnet/format.dart';

class RouterConfig {
  String host;
  String user;
  String pass;

  RouterConfig({
    this.host = '192.168.1.1',
    this.user = 'admin',
    this.pass = '',
  });

  Map<String, dynamic> toJson() => {'host': host, 'user': user, 'pass': pass};

  factory RouterConfig.fromJson(Map<String, dynamic> j) => RouterConfig(
        host: (j['host'] as String?) ?? '192.168.1.1',
        user: (j['user'] as String?) ?? 'admin',
        pass: (j['pass'] as String?) ?? '',
      );

  RouterConfig copy() => RouterConfig(host: host, user: user, pass: pass);

  bool get isConfigured => host.isNotEmpty && user.isNotEmpty && pass.isNotEmpty;
}

class Household {
  String id; // "govCode-landline"
  String landline;
  String govCode;
  int planTotalBytes; // إجمالي الباقة، إدخال يدوي لحد ما الراوتر يدّي عدّاد
  int renewalDay; // يوم التجديد في الشهر 1..28
  RouterConfig router;

  Household({
    required this.id,
    required this.landline,
    required this.govCode,
    this.planTotalBytes = 0,
    this.renewalDay = 1,
    RouterConfig? router,
  }) : router = router ?? RouterConfig();

  Map<String, dynamic> toJson() => {
        'id': id,
        'landline': landline,
        'govCode': govCode,
        'planTotalBytes': planTotalBytes,
        'renewalDay': renewalDay,
        'router': router.toJson(),
      };

  factory Household.fromJson(Map<String, dynamic> j) => Household(
        id: j['id'] as String,
        landline: (j['landline'] as String?) ?? '',
        govCode: (j['govCode'] as String?) ?? '',
        planTotalBytes: (j['planTotalBytes'] as num?)?.toInt() ?? 0,
        renewalDay: (j['renewalDay'] as num?)?.toInt() ?? 1,
        router: j['router'] is Map
            ? RouterConfig.fromJson(Map<String, dynamic>.from(j['router'] as Map))
            : null,
      );
}

class Account {
  String id;
  String householdId;
  String name;
  String role; // admin | member
  String status; // active | pending
  String salt;
  String hash;
  String? mac; // ماك الجهاز اللي بيتحظر من الراوتر
  int quotaBytes;
  int periodStartMs;
  int usedBytes; // استهلاك الجهاز ده في الدورة الحالية
  int createdAtMs;
  int lastSyncMs;

  Account({
    required this.id,
    required this.householdId,
    required this.name,
    required this.role,
    required this.status,
    required this.salt,
    required this.hash,
    this.mac,
    this.quotaBytes = 0,
    required this.periodStartMs,
    this.usedBytes = 0,
    required this.createdAtMs,
    this.lastSyncMs = 0,
  });

  bool get isAdmin => role == 'admin';
  bool get isActive => status == 'active';
  int get remainingBytes => quotaBytes > 0 ? (quotaBytes - usedBytes).clamp(0, quotaBytes) : 0;
  double get usedRatio => quotaBytes > 0 ? (usedBytes / quotaBytes).clamp(0.0, 1.0) : 0.0;
  bool get quotaDone => quotaBytes > 0 && usedBytes >= quotaBytes;

  Map<String, dynamic> toJson() => {
        'id': id,
        'householdId': householdId,
        'name': name,
        'role': role,
        'status': status,
        'salt': salt,
        'hash': hash,
        'mac': mac,
        'quotaBytes': quotaBytes,
        'periodStartMs': periodStartMs,
        'usedBytes': usedBytes,
        'createdAtMs': createdAtMs,
        'lastSyncMs': lastSyncMs,
      };

  factory Account.fromJson(Map<String, dynamic> j) => Account(
        id: j['id'] as String,
        householdId: j['householdId'] as String,
        name: (j['name'] as String?) ?? '',
        role: (j['role'] as String?) ?? 'member',
        status: (j['status'] as String?) ?? 'active',
        salt: (j['salt'] as String?) ?? '',
        hash: (j['hash'] as String?) ?? '',
        mac: j['mac'] as String?,
        quotaBytes: (j['quotaBytes'] as num?)?.toInt() ?? 0,
        periodStartMs: (j['periodStartMs'] as num?)?.toInt() ?? 0,
        usedBytes: (j['usedBytes'] as num?)?.toInt() ?? 0,
        createdAtMs: (j['createdAtMs'] as num?)?.toInt() ?? 0,
        lastSyncMs: (j['lastSyncMs'] as num?)?.toInt() ?? 0,
      );

  Account copy() => Account.fromJson(toJson());
}

/// آخر تقرير وصل من موبايل عضو على الشبكة المحلية.
class MemberReport {
  int usedBytes;
  int lastSeenMs;
  MemberReport({required this.usedBytes, required this.lastSeenMs});

  Map<String, dynamic> toJson() => {'usedBytes': usedBytes, 'lastSeenMs': lastSeenMs};
  factory MemberReport.fromJson(Map<String, dynamic> j) => MemberReport(
        usedBytes: (j['usedBytes'] as num?)?.toInt() ?? 0,
        lastSeenMs: (j['lastSeenMs'] as num?)?.toInt() ?? 0,
      );
}

class RouterDevice {
  final String name;
  final String mac;
  final String? ipv4;
  final String? ipv6;
  final bool blocked;
  final bool online;

  const RouterDevice({
    required this.name,
    required this.mac,
    this.ipv4,
    this.ipv6,
    this.blocked = false,
    this.online = true,
  });

  String get displayName => name.trim().isEmpty ? mac : name.trim();

  RouterDevice copyWith({String? name, bool? blocked, bool? online}) => RouterDevice(
        name: name ?? this.name,
        mac: mac,
        ipv4: ipv4,
        ipv6: ipv6,
        blocked: blocked ?? this.blocked,
        online: online ?? this.online,
      );

  @override
  String toString() => 'RouterDevice($name, $mac, ${ipv4 ?? '-'}, blocked=$blocked)';
}

/// دورة الفاتورة: بتبدأ من يوم التجديد في الشهر.
DateTime cycleStart(DateTime now, int renewalDay) {
  final day = renewalDay.clamp(1, 28);
  if (now.day >= day) {
    return DateTime(now.year, now.month, day);
  }
  final prevMonth = DateTime(now.year, now.month - 1, 1);
  final lastDay = DateTime(prevMonth.year, prevMonth.month + 1, 0).day;
  return DateTime(prevMonth.year, prevMonth.month, day > lastDay ? lastDay : day);
}

DateTime cycleEnd(DateTime start, int renewalDay) {
  final day = renewalDay.clamp(1, 28);
  final next = DateTime(start.year, start.month + 1, 1);
  final lastDay = DateTime(next.year, next.month + 1, 0).day;
  return DateTime(next.year, next.month, day > lastDay ? lastDay : day);
}

String planLabel(int totalBytes) => totalBytes > 0 ? '${fmtGb(totalBytes)} جيجا' : 'مش متحددة';
