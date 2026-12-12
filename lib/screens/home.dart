import 'package:flutter/material.dart';
import 'package:hasatelnet/format.dart';
import 'package:hasatelnet/store.dart';
import 'package:hasatelnet/theme.dart';
import 'package:hasatelnet/usage/native_usage.dart';
import 'package:hasatelnet/widgets/gauge.dart';
import 'package:hasatelnet/widgets/ui.dart';

class HomeTab extends StatefulWidget {
  final AppState state;
  final Future<void> Function() onRefresh;
  const HomeTab({super.key, required this.state, required this.onRefresh});

  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab> {
  WifiInfo? _wifi;

  @override
  void initState() {
    super.initState();
    _loadWifi();
  }

  Future<void> _loadWifi() async {
    final info = await NativeUsage.wifiInfo();
    if (mounted) setState(() => _wifi = info);
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    return AnimatedBuilder(
      animation: state,
      builder: (context, _) {
        final me = state.me;
        final home = state.home;
        if (me == null || home == null) {
          return const Center(child: CircularProgressIndicator());
        }
        final admin = me.isAdmin;
        final total = admin ? home.planTotalBytes : me.quotaBytes;
        final used = admin ? state.householdUsedBytes : me.usedBytes;
        final ratio = total > 0 ? (used / total).clamp(0.0, 1.0) : 0.0;
        final remaining = total > 0 ? (total - used).clamp(0, total) : 0;
        final finished = state.householdAccounts.where((a) => a.quotaDone).length;
        final online = state.householdAccounts.where(state.isMemberOnline).length;

        return RefreshIndicator(
          onRefresh: () async {
            await widget.onRefresh();
            await _loadWifi();
          },
          color: AppColors.cyan,
          backgroundColor: AppColors.surface,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('أهلاً يا ${me.name}', style: kH1),
                        const SizedBox(height: 2),
                        Text('بيت ${home.landline} · محافظة ${home.govCode}', style: kMuted),
                      ],
                    ),
                  ),
                  Pill(
                    text: admin ? 'أدمن البيت' : 'عضو',
                    color: admin ? AppColors.violet : AppColors.cyan,
                    icon: admin ? Icons.shield_outlined : Icons.person_outline,
                  ),
                ],
              ),
              const SizedBox(height: 16),
              SectionCard(
                padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 16),
                child: Column(
                  children: [
                    QuotaGauge(
                      value: ratio,
                      centerValue: total > 0 ? fmtPct(ratio) : '—',
                      centerLabel: admin ? 'مستهلك من الباقة' : 'مستهلك من حصتك',
                      caption: total > 0
                          ? '${fmtBytes(used)} من ${fmtGb(total)} جيجا'
                          : 'مفيش باقة متحددة',
                    ),
                    const SizedBox(height: 18),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _MiniStat(
                          label: 'فاضل',
                          value: total > 0 ? fmtBytes(remaining) : '—',
                          color: AppColors.teal,
                        ),
                        Container(
                          width: 1,
                          height: 34,
                          margin: const EdgeInsets.symmetric(horizontal: 18),
                          color: AppColors.border,
                        ),
                        _MiniStat(
                          label: 'استهلكت',
                          value: fmtBytes(used),
                          color: AppColors.cyan,
                        ),
                      ],
                    ),
                    if (total <= 0 && admin) ...[
                      const SizedBox(height: 14),
                      const Text('حدّد إجمالي الباقة من الإعدادات عشان النسبة تتحسب.',
                          style: kMuted, textAlign: TextAlign.center),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  StatTile(
                    label: 'سرعة الواي فاي',
                    value: _wifi == null ? '—' : fmtSpeed(_wifi!.linkSpeedMbps),
                    icon: Icons.wifi,
                    color: AppColors.cyan,
                  ),
                  const SizedBox(width: 10),
                  StatTile(
                    label: 'باقي للتجديد',
                    value: fmtCountdown(state.cycleEndDate, DateTime.now()),
                    icon: Icons.event_repeat,
                    color: AppColors.violet,
                  ),
                  const SizedBox(width: 10),
                  StatTile(
                    label: me.quotaDone ? 'خلصت حصتك' : 'حصتك',
                    value: me.quotaBytes > 0 ? fmtGb(me.quotaBytes) : '—',
                    icon: me.quotaDone ? Icons.block : Icons.savings_outlined,
                    color: me.quotaDone ? AppColors.red : AppColors.teal,
                  ),
                ],
              ),
              const SizedBox(height: 14),
              if (admin)
                SectionCard(
                  title: 'البيت دلوقتي',
                  trailing: Text('${state.householdAccounts.length} أفراد', style: kMuted),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          StatTile(
                            label: 'متصلين',
                            value: '$online',
                            icon: Icons.wifi_tethering,
                            color: AppColors.green,
                          ),
                          const SizedBox(width: 10),
                          StatTile(
                            label: 'خلصوا حصتهم',
                            value: '$finished',
                            icon: Icons.timer_off_outlined,
                            color: AppColors.amber,
                          ),
                          const SizedBox(width: 10),
                          StatTile(
                            label: 'باقة البيت',
                            value: home.planTotalBytes > 0
                                ? '${fmtGb(home.planTotalBytes)} جيجا'
                                : '—',
                            icon: Icons.inventory_2_outlined,
                            color: AppColors.cyan,
                          ),
                        ],
                      ),
                      if (state.pendingMembers.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        NoticeBanner(
                          message: '${state.pendingMembers.length} عضو مستني موافقتك في تاب الأعضاء.',
                          icon: Icons.how_to_reg_outlined,
                        ),
                      ],
                    ],
                  ),
                ),
              if (state.usageError != null) ...[
                const SizedBox(height: 14),
                NoticeBanner(
                  message: state.usageError!,
                  color: AppColors.amber,
                  icon: Icons.analytics_outlined,
                  actionLabel: 'افتح الإعدادات',
                  onAction: () => NativeUsage.openSettings(),
                ),
              ],
              const SizedBox(height: 14),
              SectionCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.info_outline, size: 18, color: AppColors.textSecondary),
                        SizedBox(width: 8),
                        Expanded(child: Text('الاستهلاك بيتقاس إزاي؟', style: kH2)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'الراوتر بتاع اتصالات مافيهوش عدّاد لكل جهاز، فكل موبايل بيقيس استهلاكه هو '
                      'ويبعته لجهاز الأدمن على شبكة البيت. الأجهزة المتصلة والحظر بيتقروا من الراوتر نفسه.',
                      style: kMuted,
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _MiniStat extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  const _MiniStat({required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(value,
            style: TextStyle(
                fontFamily: 'Almarai', fontSize: 17, fontWeight: FontWeight.w800, color: color)),
        const SizedBox(height: 2),
        Text(label, style: kMuted),
      ],
    );
  }
}
