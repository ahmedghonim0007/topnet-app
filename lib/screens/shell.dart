import 'dart:async';

import 'package:flutter/material.dart';
import 'package:hasatelnet/lan/lan_sync.dart';
import 'package:hasatelnet/store.dart';
import 'package:hasatelnet/theme.dart';
import 'package:hasatelnet/widgets/brand_mark.dart';

import 'devices.dart';
import 'home.dart';
import 'members.dart';
import 'settings.dart';
import 'usage.dart';

class ShellScreen extends StatefulWidget {
  final AppState state;
  final int initialTab;
  const ShellScreen({super.key, required this.state, this.initialTab = 0});

  @override
  State<ShellScreen> createState() => _ShellScreenState();
}

class _ShellScreenState extends State<ShellScreen> {
  late int _index = widget.initialTab;
  Timer? _timer;
  final LanHost _host = LanHost();
  bool _hostRunning = false;

  AppState get state => widget.state;

  @override
  void initState() {
    super.initState();
    _startHost();
    _tick();
    _timer = Timer.periodic(const Duration(seconds: 60), (_) => _tick());
  }

  @override
  void dispose() {
    _timer?.cancel();
    _host.stop();
    super.dispose();
  }

  Future<void> _startHost() async {
    if (!state.isAdmin || !state.lanHostOn) return;
    final home = state.home;
    if (home == null) return;
    try {
      await _host.start(
        householdId: home.id,
        snapshot: () => {
          'app': 'hasatelnet',
          'householdId': home.id,
          'planTotalBytes': home.planTotalBytes,
          'renewalDay': home.renewalDay,
          'quotas': {for (final a in state.householdAccounts) a.id: a.quotaBytes},
        },
        onReport: (report) {
          final id = report['accountId']?.toString();
          final used = (report['usedBytes'] as num?)?.toInt() ?? 0;
          if (id != null) {
            state.applyMemberReport(id, used, name: report['name']?.toString());
          }
        },
      );
      if (mounted) setState(() => _hostRunning = true);
    } catch (_) {
      if (mounted) setState(() => _hostRunning = false);
    }
  }

  Future<void> _tick() async {
    await state.refreshSelfUsage();
    final home = state.home;
    final me = state.me;
    if (home == null || me == null) return;
    if (state.isAdmin) return;
    final host = state.lanHostIp ?? await LanClient.discover(home.id);
    if (host == null) {
      state.lastSyncMessage = 'مش لاقي جهاز الأدمن على الشبكة';
      state.notify();
      return;
    }
    state.lanHostIp = host;
    final res = await LanClient.pushReport(
      host: host,
      householdId: home.id,
      accountId: me.id,
      name: me.name,
      usedBytes: me.usedBytes,
    );
    if (res != null) {
      final quotas = <String, int>{};
      final raw = res['quotas'];
      if (raw is Map) {
        raw.forEach((k, v) => quotas[k.toString()] = (v as num?)?.toInt() ?? 0);
      }
      await state.applyHouseholdConfig(
        planTotalBytes: (res['planTotalBytes'] as num?)?.toInt() ?? 0,
        renewalDay: (res['renewalDay'] as num?)?.toInt() ?? home.renewalDay,
        quotas: quotas,
      );
    } else {
      state.lastSyncMessage = 'التزامن مع الأدمن فشل — جرب تاني';
      state.notify();
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = state.me;
    final pending = state.pendingMembers.length;
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: Row(
          children: [
            const BrandMark(size: 30, radiusFactor: 0.28),
            const SizedBox(width: 10),
            const Text('توب نت',
                style: TextStyle(
                    fontFamily: 'Almarai', fontWeight: FontWeight.w800, fontSize: 19)),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'تحديث',
            onPressed: _tick,
            icon: const Icon(Icons.refresh, color: AppColors.textSecondary),
          ),
          IconButton(
            tooltip: 'الإعدادات',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                  builder: (_) => SettingsScreen(state: state, hostRunning: _hostRunning)),
            ),
            icon: const Icon(Icons.settings_outlined, color: AppColors.textSecondary),
          ),
        ],
      ),
      body: IndexedStack(
        index: _index,
        children: [
          HomeTab(state: state, onRefresh: _tick),
          UsageTab(state: state),
          DevicesTab(state: state),
          MembersTab(state: state),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        backgroundColor: AppColors.surface,
        indicatorColor: AppColors.violet.withOpacity(0.25),
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.speed_outlined, color: AppColors.textSecondary),
            selectedIcon: Icon(Icons.speed, color: AppColors.cyan),
            label: 'الرئيسية',
          ),
          const NavigationDestination(
            icon: Icon(Icons.pie_chart_outline, color: AppColors.textSecondary),
            selectedIcon: Icon(Icons.pie_chart, color: AppColors.cyan),
            label: 'الاستهلاك',
          ),
          const NavigationDestination(
            icon: Icon(Icons.devices_outlined, color: AppColors.textSecondary),
            selectedIcon: Icon(Icons.devices, color: AppColors.cyan),
            label: 'المتصلون',
          ),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: pending > 0,
              label: Text('$pending'),
              child: Icon(
                  me?.isAdmin == true ? Icons.group_outlined : Icons.person_outline,
                  color: AppColors.textSecondary),
            ),
            selectedIcon: Icon(me?.isAdmin == true ? Icons.group : Icons.person,
                color: AppColors.cyan),
            label: me?.isAdmin == true ? 'الأعضاء' : 'حسابي',
          ),
        ],
      ),
    );
  }
}
