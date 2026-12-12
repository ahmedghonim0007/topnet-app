// حالة التطبيق وتخزينها: الحسابات، البيت، الاستهلاك، والجلسة.
// كل حاجة بتتخزن في ملف JSON واحد في مساحة التطبيق، فالتطبيق شغال من غير إنترنت.

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:hasatelnet/auth.dart';
import 'package:hasatelnet/format.dart';
import 'package:hasatelnet/gov.dart';
import 'package:hasatelnet/models.dart';
import 'package:hasatelnet/router/mock_router.dart';
import 'package:hasatelnet/router/router_api.dart';
import 'package:hasatelnet/router/zte_client.dart';
import 'package:hasatelnet/usage/native_usage.dart';
import 'package:path_provider/path_provider.dart';

class AuthResult {
  final bool ok;
  final String? error;
  final Account? account;
  const AuthResult(this.ok, {this.error, this.account});
}

class AppState extends ChangeNotifier {
  AppState({Directory? dir}) : _dir = dir;

  static const int kMaxFails = 5;
  static const Duration kLockDuration = Duration(minutes: 2);

  final Map<String, Household> households = {};
  final List<Account> accounts = [];
  final Map<String, MemberReport> reports = {};
  String? sessionAccountId;
  bool mockRouter = false;
  bool lanHostOn = true;

  String? usageError;
  String? lastSyncMessage;
  DateTime? lastSyncAt;
  String? lanHostIp;

  /// لإعادة بناء الشاشة من غير ما نغيّر حاجة (زرار «اتأكد تاني»).
  void notify() => notifyListeners();

  void setLanHostIp(String? ip) {
    lanHostIp = ip;
    notifyListeners();
  }

  bool loaded = false;
  bool demoMode = false;
  List<AppUsage>? demoApps;
  Directory? _dir;
  File? _file;
  final Map<String, int> _fails = {};
  final Map<String, int> _lockUntil = {};

  Account? get me {
    final id = sessionAccountId;
    if (id == null) return null;
    for (final a in accounts) {
      if (a.id == id) return a;
    }
    return null;
  }

  Household? get home {
    final a = me;
    if (a == null) return null;
    return households[a.householdId];
  }

  bool get isAdmin => me?.isAdmin ?? false;

  List<Account> get householdAccounts {
    final h = home;
    if (h == null) return const [];
    final list = accounts.where((a) => a.householdId == h.id).toList();
    list.sort((a, b) {
      if (a.isAdmin != b.isAdmin) return a.isAdmin ? -1 : 1;
      return a.createdAtMs.compareTo(b.createdAtMs);
    });
    return list;
  }

  List<Account> get pendingMembers =>
      householdAccounts.where((a) => !a.isActive).toList();

  DateTime get cycleStartDate {
    final h = home;
    return cycleStart(DateTime.now(), h?.renewalDay ?? 1);
  }

  DateTime get cycleEndDate {
    final h = home;
    return cycleEnd(cycleStartDate, h?.renewalDay ?? 1);
  }

  int get householdUsedBytes {
    var sum = 0;
    for (final a in householdAccounts) {
      sum += a.usedBytes;
    }
    return sum;
  }

  int get planRemainingBytes {
    final total = home?.planTotalBytes ?? 0;
    if (total <= 0) return 0;
    return (total - householdUsedBytes).clamp(0, total);
  }

  double get planUsedRatio {
    final total = home?.planTotalBytes ?? 0;
    if (total <= 0) return 0;
    return (householdUsedBytes / total).clamp(0.0, 1.0);
  }

  RouterApi routerApi() {
    if (mockRouter) return MockRouter();
    final h = home;
    return ZteRouterClient(h?.router ?? RouterConfig());
  }

  // ---------- التخزين ----------

  Future<void> load() async {
    try {
      final dir = _dir ?? await getApplicationSupportDirectory();
      _dir = dir;
      _file = File('${dir.path}/hasatelnet.json');
      if (await _file!.exists()) {
        final raw = await _file!.readAsString();
        final data = jsonDecode(raw) as Map<String, dynamic>;
        for (final h in (data['households'] as List? ?? const [])) {
          final hh = Household.fromJson(Map<String, dynamic>.from(h as Map));
          households[hh.id] = hh;
        }
        for (final a in (data['accounts'] as List? ?? const [])) {
          accounts.add(Account.fromJson(Map<String, dynamic>.from(a as Map)));
        }
        for (final entry in (data['reports'] as Map? ?? const {}).entries) {
          reports[entry.key.toString()] =
              MemberReport.fromJson(Map<String, dynamic>.from(entry.value as Map));
        }
        sessionAccountId = data['sessionAccountId'] as String?;
        mockRouter = (data['mockRouter'] as bool?) ?? false;
        lanHostIp = data['lanHostIp'] as String?;
        lanHostOn = (data['lanHostOn'] as bool?) ?? true;
        final lock = (data['locks'] as Map? ?? const {});
        for (final e in lock.entries) {
          _lockUntil[e.key.toString()] = (e.value as num).toInt();
        }
      }
    } catch (e) {
      debugPrint('load failed: $e');
    }
    _rollover();
    loaded = true;
    notifyListeners();
  }

  Future<void> save() async {
    try {
      final file = _file;
      if (file == null) return;
      final data = <String, dynamic>{
        'version': 1,
        'households': households.values.map((h) => h.toJson()).toList(),
        'accounts': accounts.map((a) => a.toJson()).toList(),
        'reports': reports.map((k, v) => MapEntry(k, v.toJson())),
        'sessionAccountId': sessionAccountId,
        'mockRouter': mockRouter,
        'lanHostIp': lanHostIp,
        'lanHostOn': lanHostOn,
        'locks': _lockUntil,
      };
      final tmp = File('${file.path}.tmp');
      await tmp.writeAsString(jsonEncode(data));
      await tmp.rename(file.path);
    } catch (e) {
      debugPrint('save failed: $e');
    }
  }

  void _rollover() {
    final now = DateTime.now();
    for (final h in households.values) {
      final start = cycleStart(now, h.renewalDay).millisecondsSinceEpoch;
      for (final a in accounts.where((a) => a.householdId == h.id)) {
        if (a.periodStartMs != start) {
          a.periodStartMs = start;
          a.usedBytes = 0;
        }
      }
    }
    reports.removeWhere((_, __) => false);
  }

  // ---------- الحسابات ----------

  String _newId() {
    final rnd = Random.secure();
    final bytes = List<int>.generate(8, (_) => rnd.nextInt(256));
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  Future<AuthResult> register({
    required String name,
    required String landline,
    required String govCode,
    required String password,
  }) async {
    final cleanName = name.trim();
    if (cleanName.length < 2) {
      return const AuthResult(false, error: 'اكتب اسمك زي ما عايز يظهر في البيت');
    }
    final landlineError = validateLandline(landline);
    if (landlineError != null) return AuthResult(false, error: landlineError);
    final pw = checkPassword(password);
    if (!pw.ok) return AuthResult(false, error: pw.error);

    final hid = householdIdFor(govCode, landline);
    var household = households[hid];
    final isFirst = household == null;
    if (household == null) {
      household = Household(
        id: hid,
        landline: landline.replaceAll(RegExp(r'[^0-9]'), ''),
        govCode: govCode,
        renewalDay: DateTime.now().day.clamp(1, 28),
      );
      households[hid] = household;
    }
    if (accounts.any((a) => a.householdId == hid && a.name.trim() == cleanName)) {
      return const AuthResult(false, error: 'في حد بنفس الاسم في البيت ده. اختار اسم تاني.');
    }
    final salt = newSalt();
    final now = DateTime.now();
    final account = Account(
      id: _newId(),
      householdId: hid,
      name: cleanName,
      role: isFirst ? 'admin' : 'member',
      status: isFirst ? 'active' : 'pending',
      salt: salt,
      hash: hashPassword(password, salt),
      periodStartMs: cycleStart(now, household.renewalDay).millisecondsSinceEpoch,
      createdAtMs: now.millisecondsSinceEpoch,
    );
    accounts.add(account);
    sessionAccountId = account.id;
    await save();
    notifyListeners();
    return AuthResult(true, account: account);
  }

  List<Account> membersOf(String householdId) =>
      accounts.where((a) => a.householdId == householdId).toList();

  /// الحسابات اللي في البيت ده عشان شاشة الدخول تعرض الأسماء.
  List<Account> accountsForHousehold(String govCode, String landline) {
    final hid = householdIdFor(govCode, landline);
    return membersOf(hid);
  }

  Future<AuthResult> login({required Account account, required String password}) async {
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final lock = _lockUntil[account.id] ?? 0;
    if (lock > nowMs) {
      final seconds = ((lock - nowMs) / 1000).ceil();
      return AuthResult(false, error: 'الحساب مقفول مؤقتًا. جرب تاني بعد $seconds ثانية.');
    }
    if (!verifyPassword(password, account.salt, account.hash)) {
      final fails = (_fails[account.id] ?? 0) + 1;
      _fails[account.id] = fails;
      if (fails >= kMaxFails) {
        _lockUntil[account.id] = nowMs + kLockDuration.inMilliseconds;
        _fails[account.id] = 0;
        await save();
        return const AuthResult(false,
            error: 'الحساب اتقفل دقيقتين بعد ٥ محاولات غلط. ده حماية لحسابك.');
      }
      final left = kMaxFails - fails;
      return AuthResult(false, error: 'كلمة السر غلط. فاضل $left محاولة قبل ما الحساب يتقفل.');
    }
    _fails.remove(account.id);
    _lockUntil.remove(account.id);
    sessionAccountId = account.id;
    await save();
    notifyListeners();
    return AuthResult(true, account: account);
  }

  Future<void> signOut() async {
    sessionAccountId = null;
    await save();
    notifyListeners();
  }

  Future<void> approve(Account account, bool approve) async {
    if (!isAdmin) return;
    account.status = approve ? 'active' : 'pending';
    await save();
    notifyListeners();
  }

  Future<void> removeMember(Account account) async {
    if (!isAdmin || account.id == me?.id) return;
    accounts.removeWhere((a) => a.id == account.id);
    reports.remove(account.id);
    await save();
    notifyListeners();
  }

  Future<void> setQuota(Account account, int bytes) async {
    if (!isAdmin) return;
    account.quotaBytes = bytes < 0 ? 0 : bytes;
    await save();
    notifyListeners();
  }

  Future<void> setMemberMac(Account account, String? mac) async {
    account.mac = mac;
    await save();
    notifyListeners();
  }

  Future<void> setPlanTotal(int bytes) async {
    final h = home;
    if (h == null) return;
    h.planTotalBytes = bytes < 0 ? 0 : bytes;
    await save();
    notifyListeners();
  }

  Future<void> setRenewalDay(int day) async {
    final h = home;
    if (h == null) return;
    h.renewalDay = day.clamp(1, 28);
    _rollover();
    await save();
    notifyListeners();
  }

  Future<void> renewNow() async {
    final h = home;
    if (h == null) return;
    final startMs = DateTime.now().millisecondsSinceEpoch;
    for (final a in accounts.where((a) => a.householdId == h.id)) {
      a.usedBytes = 0;
      a.periodStartMs = startMs;
    }
    reports.clear();
    await save();
    notifyListeners();
  }

  Future<void> saveRouterConfig(RouterConfig cfg) async {
    final h = home;
    if (h == null) return;
    h.router = cfg;
    await save();
    notifyListeners();
  }

  Future<void> setMockRouter(bool value) async {
    mockRouter = value;
    await save();
    notifyListeners();
  }

  // ---------- الاستهلاك ----------

  /// بيقرا استهلاك الموبايل ده من نظام أندرويد من أول الدورة.
  Future<void> refreshSelfUsage() async {
    final account = me;
    if (account == null) return;
    if (demoMode) return;
    if (kIsWeb) return;
    try {
      final allowed = await NativeUsage.hasPermission();
      if (!allowed) {
        usageError = 'محتاج صلاحية «الاستخدام» عشان أقدر أقيس استهلاك النت على الموبايل ده.';
        notifyListeners();
        return;
      }
      final total = await NativeUsage.wifiBytesSince(cycleStartDate);
      usageError = null;
      if (total > account.usedBytes) {
        account.usedBytes = total;
        await save();
      }
      notifyListeners();
    } catch (e) {
      usageError = 'مش قادر أقرا استهلاك الموبايل: $e';
      notifyListeners();
    }
  }

  Future<List<AppUsage>> appBreakdown() async {
    if (demoApps != null) return demoApps!;
    if (kIsWeb) return const [];
    try {
      final allowed = await NativeUsage.hasPermission();
      if (!allowed) return const [];
      return NativeUsage.perAppWifiSince(cycleStartDate);
    } catch (_) {
      return const [];
    }
  }

  /// تقرير عضو وصل على الشبكة المحلية للأدمن.
  void applyMemberReport(String accountId, int usedBytes, {String? name}) {
    for (final a in accounts) {
      if (a.id == accountId) {
        a.usedBytes = usedBytes;
        a.lastSyncMs = DateTime.now().millisecondsSinceEpoch;
        if (name != null && name.trim().isNotEmpty) a.name = name.trim();
      }
    }
    reports[accountId] =
        MemberReport(usedBytes: usedBytes, lastSeenMs: DateTime.now().millisecondsSinceEpoch);
    lastSyncAt = DateTime.now();
    save();
    notifyListeners();
  }

  /// عضو استلم إعدادات البيت من جهاز الأدمن.
  Future<void> applyHouseholdConfig({
    required int planTotalBytes,
    required int renewalDay,
    Map<String, int> quotas = const {},
  }) async {
    final h = home;
    if (h == null) return;
    h.planTotalBytes = planTotalBytes;
    if (h.renewalDay != renewalDay) {
      h.renewalDay = renewalDay;
      _rollover();
    }
    final myId = me?.id;
    if (myId != null && quotas.containsKey(myId)) {
      me!.quotaBytes = quotas[myId] ?? 0;
    }
    lastSyncMessage = 'اتزامن مع جهاز الأدمن';
    lastSyncAt = DateTime.now();
    await save();
    notifyListeners();
  }

  bool isMemberOnline(Account a) {
    if (a.id == me?.id) return true;
    final r = reports[a.id];
    if (r == null) return false;
    return DateTime.now().millisecondsSinceEpoch - r.lastSeenMs < 3 * 60 * 1000;
  }
}

/// بيانات تجريبية للعرض والتصوير (بتتضمن في نسخة الديمو بس).
void seedDemo(AppState state) {
  final now = DateTime.now();
  final start = cycleStart(now, 5);
  final household = Household(
    id: '2-23456789',
    landline: '23456789',
    govCode: '2',
    planTotalBytes: 200 * kGb,
    renewalDay: 5,
  );
  state.households[household.id] = household;

  Account make(String id, String name, String role, String status, int quota, int used) => Account(
        id: id,
        householdId: household.id,
        name: name,
        role: role,
        status: status,
        salt: 'demo',
        hash: 'demo',
        quotaBytes: quota * kGb,
        periodStartMs: start.millisecondsSinceEpoch,
        usedBytes: used * kGb,
        createdAtMs: now.millisecondsSinceEpoch,
        lastSyncMs: now.millisecondsSinceEpoch,
      );

  state.accounts.addAll([
    make('a1', 'أحمد', 'admin', 'active', 50, 32),
    make('a2', 'منى', 'member', 'active', 30, 28),
    make('a3', 'يوسف', 'member', 'active', 20, 6),
    make('a4', 'سارة', 'member', 'pending', 0, 0),
  ]);
  state.reports['a2'] = MemberReport(
      usedBytes: 28 * kGb, lastSeenMs: now.millisecondsSinceEpoch - 20000);
  state.reports['a3'] = MemberReport(
      usedBytes: 6 * kGb, lastSeenMs: now.millisecondsSinceEpoch - 40 * 60 * 1000);
  state.sessionAccountId = 'a1';
  state.mockRouter = true;
  state.demoMode = true;
  state.demoApps = [
    const AppUsage('com.google.android.youtube', 'يوتيوب', 18 * kGb + 300 * kMb),
    const AppUsage('com.whatsapp', 'واتساب', 6 * kGb + 200 * kMb),
    const AppUsage('com.zhiliaoapp.musically', 'تيك توك', 4 * kGb + 800 * kMb),
    const AppUsage('com.facebook.katana', 'فيسبوك', 3 * kGb + 100 * kMb),
    const AppUsage('com.instagram.android', 'إنستجرام', 2 * kGb + 400 * kMb),
    const AppUsage('com.android.chrome', 'كروم', 1200 * kMb),
    const AppUsage('org.telegram.messenger', 'تليجرام', 900 * kMb),
    const AppUsage('com.spotify.music', 'سبوتيفاي', 600 * kMb),
  ];
  state.loaded = true;
}
