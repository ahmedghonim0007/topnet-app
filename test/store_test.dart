import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hasatelnet/auth.dart';
import 'package:hasatelnet/format.dart';
import 'package:hasatelnet/store.dart';

void main() {
  late Directory dir;

  setUp(() async {
    kHashIterations = 300;
    dir = await Directory.systemTemp.createTemp('hasatelnet_test');
  });

  tearDown(() async {
    if (await dir.exists()) await dir.delete(recursive: true);
  });

  test('أول حساب في البيت بيبقى أدمن، والتاني بيستنى موافقة', () async {
    final state = AppState(dir: dir);
    await state.load();
    final admin = await state.register(
        name: 'أحمد', landline: '23456789', govCode: '2', password: 'ahmed2026');
    expect(admin.ok, isTrue);
    expect(admin.account!.isAdmin, isTrue);
    expect(admin.account!.isActive, isTrue);

    final member = await state.register(
        name: 'منى', landline: '23456789', govCode: '2', password: 'mona2026');
    expect(member.ok, isTrue);
    expect(member.account!.isAdmin, isFalse);
    expect(member.account!.isActive, isFalse);
    expect(state.pendingMembers.length, 1);

    // الموافقة بتحصل من جهاز الأدمن.
    state.sessionAccountId = admin.account!.id;
    await state.approve(member.account!, true);
    expect(member.account!.isActive, isTrue);
    expect(state.pendingMembers, isEmpty);
  });

  test('الحصة والاستهلاك', () async {
    final state = AppState(dir: dir);
    await state.load();
    await state.register(name: 'أحمد', landline: '23456789', govCode: '2', password: 'ahmed2026');
    final me = state.me!;
    await state.setQuota(me, 10 * kGb);
    me.usedBytes = 4 * kGb;
    expect(me.remainingBytes, 6 * kGb);
    expect(me.usedRatio, closeTo(0.4, 0.001));
    expect(me.quotaDone, isFalse);
    me.usedBytes = 12 * kGb;
    expect(me.quotaDone, isTrue);
    expect(me.remainingBytes, 0);
  });

  test('الحساب بيتقفل بعد ٥ محاولات غلط', () async {
    final state = AppState(dir: dir);
    await state.load();
    await state.register(name: 'أحمد', landline: '23456789', govCode: '2', password: 'ahmed2026');
    final me = state.me!;
    await state.signOut();
    for (var i = 0; i < 4; i++) {
      final r = await state.login(account: me, password: 'wrong123');
      expect(r.ok, isFalse);
      expect(r.error, contains('غلط'));
    }
    final fifth = await state.login(account: me, password: 'wrong123');
    expect(fifth.ok, isFalse);
    expect(fifth.error, contains('اتقفل'));
    final locked = await state.login(account: me, password: 'ahmed2026');
    expect(locked.ok, isFalse);
    expect(locked.error, contains('مقفول'));
  });

  test('البيانات بتتحفظ وتترجع بعد ما التطبيق يتقفل', () async {
    final state = AppState(dir: dir);
    await state.load();
    await state.register(name: 'أحمد', landline: '23456789', govCode: '2', password: 'ahmed2026');
    await state.setPlanTotal(200 * kGb);
    await state.setRenewalDay(5);
    await state.save();

    final again = AppState(dir: dir);
    await again.load();
    expect(again.accounts.length, 1);
    expect(again.me?.name, 'أحمد');
    expect(again.home?.planTotalBytes, 200 * kGb);
    expect(again.home?.renewalDay, 5);
  });

  test('التجديد بيصفّر استهلاك البيت', () async {
    final state = AppState(dir: dir);
    await state.load();
    await state.register(name: 'أحمد', landline: '23456789', govCode: '2', password: 'ahmed2026');
    state.me!.usedBytes = 9 * kGb;
    expect(state.householdUsedBytes, 9 * kGb);
    await state.renewNow();
    expect(state.householdUsedBytes, 0);
  });

  test('نسبة الباقة بتتحسب على مجموع البيت', () async {
    final state = AppState(dir: dir);
    await state.load();
    await state.register(name: 'أحمد', landline: '23456789', govCode: '2', password: 'ahmed2026');
    final member = await state.register(
        name: 'منى', landline: '23456789', govCode: '2', password: 'mona2026');
    final adminAccount = state.accounts.first;
    state.sessionAccountId = adminAccount.id;
    await state.approve(member.account!, true);
    adminAccount.usedBytes = 30 * kGb;
    member.account!.usedBytes = 70 * kGb;
    await state.setPlanTotal(200 * kGb);
    expect(state.planUsedRatio, closeTo(0.5, 0.001));
    expect(state.planRemainingBytes, 100 * kGb);
  });
}
