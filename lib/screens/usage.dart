import 'package:flutter/material.dart';
import 'package:hasatelnet/format.dart';
import 'package:hasatelnet/store.dart';
import 'package:hasatelnet/theme.dart';
import 'package:hasatelnet/usage/native_usage.dart';
import 'package:hasatelnet/widgets/gauge.dart';
import 'package:hasatelnet/widgets/ui.dart';

class UsageTab extends StatefulWidget {
  final AppState state;
  const UsageTab({super.key, required this.state});

  @override
  State<UsageTab> createState() => _UsageTabState();
}

class _UsageTabState extends State<UsageTab> {
  bool _loading = true;
  bool _allowed = true;
  List<AppUsage> _apps = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final allowed = widget.state.demoMode || await NativeUsage.hasPermission();
    final apps = allowed ? await widget.state.appBreakdown() : const <AppUsage>[];
    if (!mounted) return;
    setState(() {
      _allowed = allowed;
      _apps = apps;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    return AnimatedBuilder(
      animation: state,
      builder: (context, _) {
        final me = state.me;
        final used = me?.usedBytes ?? 0;
        final totalApps = _apps.fold<int>(0, (sum, a) => sum + a.bytes);
        final top = _apps.take(12).toList();
        final rest = _apps.skip(12).fold<int>(0, (sum, a) => sum + a.bytes);
        final maxBytes = top.isEmpty ? 1 : top.first.bytes;

        return RefreshIndicator(
          onRefresh: () async {
            await state.refreshSelfUsage();
            await _load();
          },
          color: AppColors.cyan,
          backgroundColor: AppColors.surface,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
            children: [
              SectionCard(
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('استهلاك الموبايل ده', style: kH2),
                          const SizedBox(height: 4),
                          Text('من أول ${fmtShortDate(state.cycleStartDate)}', style: kMuted),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(fmtBytes(used),
                            style: const TextStyle(
                                fontFamily: 'Almarai',
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                                color: AppColors.cyan)),
                        Text('واي فاي بس', style: kMuted),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              if (!_allowed)
                SectionCard(
                  child: Column(
                    children: [
                      const Icon(Icons.lock_outline, size: 34, color: AppColors.amber),
                      const SizedBox(height: 10),
                      const Text('محتاج صلاحية «الاستخدام»', style: kH2, textAlign: TextAlign.center),
                      const SizedBox(height: 6),
                      const Text(
                        'أندرويد بيسمح للتطبيق يقيس استهلاك كل تطبيق بس لما تديله صلاحية الاستخدام من إعدادات الموبايل.',
                        style: kMuted,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 14),
                      PrimaryButton(
                        label: 'افتح إعدادات الصلاحية',
                        icon: Icons.settings_outlined,
                        onPressed: () async {
                          await NativeUsage.openSettings();
                          await _load();
                        },
                      ),
                    ],
                  ),
                )
              else if (_loading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 40),
                  child: Center(child: CircularProgressIndicator(color: AppColors.cyan)),
                )
              else if (top.isEmpty)
                const EmptyState(
                  icon: Icons.insights_outlined,
                  title: 'مفيش استهلاك مسجل لحد دلوقتي',
                  subtitle: 'جرّب تفتح التطبيق تاني بعد شوية استخدام للنت على الواي فاي.',
                )
              else
                SectionCard(
                  title: 'الاستهلاك على إيه بالتفصيل',
                  trailing: Text(fmtBytes(totalApps), style: kMuted),
                  child: Column(
                    children: [
                      for (final app in top)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    width: 30,
                                    height: 30,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: AppColors.surfaceHigh,
                                      borderRadius: BorderRadius.circular(9),
                                    ),
                                    child: Text(
                                      app.label.isEmpty ? '؟' : app.label.characters.first,
                                      style: const TextStyle(
                                          fontFamily: 'Almarai',
                                          fontSize: 13,
                                          color: AppColors.cyan,
                                          fontWeight: FontWeight.w800),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(app.label,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: kBody),
                                  ),
                                  Text(fmtBytes(app.bytes),
                                      style: const TextStyle(
                                          fontFamily: 'Almarai',
                                          fontSize: 13,
                                          color: AppColors.textSecondary)),
                                ],
                              ),
                              const SizedBox(height: 6),
                              UsageBar(value: app.bytes / maxBytes),
                            ],
                          ),
                        ),
                      if (rest > 0)
                        Row(
                          children: [
                            const Icon(Icons.more_horiz, size: 16, color: AppColors.textSecondary),
                            const SizedBox(width: 6),
                            Expanded(child: Text('تطبيقات تانية', style: kMuted)),
                            Text(fmtBytes(rest), style: kMuted),
                          ],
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
