import 'package:flutter/material.dart' hide RouterConfig;
import 'package:hasatelnet/format.dart';
import 'package:hasatelnet/lan/lan_sync.dart';
import 'package:hasatelnet/models.dart';
import 'package:hasatelnet/router/zte_client.dart';
import 'package:hasatelnet/store.dart';
import 'package:hasatelnet/theme.dart';
import 'package:hasatelnet/widgets/ui.dart';

class SettingsScreen extends StatefulWidget {
  final AppState state;
  final bool hostRunning;
  const SettingsScreen({super.key, required this.state, this.hostRunning = false});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final TextEditingController _host;
  late final TextEditingController _user;
  late final TextEditingController _pass;
  late final TextEditingController _adminIp;
  bool _testing = false;
  bool _syncing = false;

  @override
  void initState() {
    super.initState();
    final router = widget.state.home?.router ?? RouterConfig();
    _host = TextEditingController(text: router.host);
    _user = TextEditingController(text: router.user);
    _pass = TextEditingController(text: router.pass);
    _adminIp = TextEditingController(text: widget.state.lanHostIp ?? '');
  }

  @override
  void dispose() {
    _host.dispose();
    _user.dispose();
    _pass.dispose();
    _adminIp.dispose();
    super.dispose();
  }

  Future<void> _saveRouter() async {
    await widget.state.saveRouterConfig(RouterConfig(
      host: _host.text.trim(),
      user: _user.text.trim(),
      pass: _pass.text,
    ));
    if (mounted) showSnack(context, 'اتحفظت بيانات الراوتر');
  }

  Future<void> _testRouter() async {
    setState(() => _testing = true);
    final client = ZteRouterClient(RouterConfig(
      host: _host.text.trim(),
      user: _user.text.trim(),
      pass: _pass.text,
    ));
    final probe = await client.probe();
    client.dispose();
    if (!mounted) return;
    setState(() => _testing = false);
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: Text(probe.authed ? 'الاتصال تمام' : 'الاتصال مش تمام', style: kH2),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(probe.message, style: kBody),
            if (probe.pages.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text('صفحات لقيناها: ${probe.pages.length}', style: kMuted),
            ],
            if (probe.log.isNotEmpty) ...[
              const SizedBox(height: 10),
              for (final line in probe.log)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text('• $line', style: kMuted.copyWith(fontSize: 11)),
                ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('تمام', style: TextStyle(fontFamily: 'Almarai', color: AppColors.cyan)),
          ),
        ],
      ),
    );
  }

  Future<void> _syncNow() async {
    final state = widget.state;
    final home = state.home;
    final me = state.me;
    if (home == null || me == null) return;
    setState(() => _syncing = true);
    final host = _adminIp.text.trim().isNotEmpty
        ? _adminIp.text.trim()
        : (state.lanHostIp ?? await LanClient.discover(home.id));
    String message;
    if (host == null) {
      message = 'مش لاقي جهاز الأدمن. اتأكد إنك على نفس الواي فاي، أو اكتب IP جهاز الأدمن.';
    } else {
      state.setLanHostIp(host);
      final res = await LanClient.pushReport(
        host: host,
        householdId: home.id,
        accountId: me.id,
        name: me.name,
        usedBytes: me.usedBytes,
      );
      if (res == null) {
        message = 'جهاز الأدمن مش بيرد على $host';
      } else {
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
        message = 'اتزامن مع الأدمن';
      }
    }
    if (!mounted) return;
    setState(() => _syncing = false);
    showSnack(context, message);
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    return AnimatedBuilder(
      animation: state,
      builder: (context, _) {
        final me = state.me;
        final home = state.home;
        final admin = me?.isAdmin ?? false;
        return Scaffold(
          appBar: AppBar(title: const Text('الإعدادات', style: kH2)),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
            children: [
              SectionCard(
                title: 'الراوتر',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'بيانات الدخول على صفحة الراوتر (موجودة على استيكر الراوتر).',
                      style: kMuted,
                    ),
                    const SizedBox(height: 14),
                    AppField(
                      label: 'عنوان الراوتر',
                      controller: _host,
                      keyboard: TextInputType.url,
                      icon: Icons.router_outlined,
                      ltr: true,
                    ),
                    const SizedBox(height: 12),
                    AppField(
                        label: 'اسم المستخدم',
                        controller: _user,
                        icon: Icons.person_outline,
                        ltr: true),
                    const SizedBox(height: 12),
                    AppField(
                      label: 'كلمة سر الراوتر',
                      controller: _pass,
                      obscure: true,
                      icon: Icons.key_outlined,
                      ltr: true,
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _testing ? null : _testRouter,
                            icon: _testing
                                ? const SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(strokeWidth: 2))
                                : const Icon(Icons.network_check, size: 16, color: AppColors.cyan),
                            label: const Text('اختبار الاتصال',
                                style: TextStyle(fontFamily: 'Almarai', color: AppColors.cyan)),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(child: PrimaryButton(label: 'حفظ', onPressed: _saveRouter)),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              SectionCard(
                title: 'الباقة',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            home == null || home.planTotalBytes <= 0
                                ? 'مفيش باقة متحددة'
                                : '${fmtGb(home.planTotalBytes)} جيجا',
                            style: kBody,
                          ),
                        ),
                        Text('التجديد يوم ${ltr('${home?.renewalDay ?? 1}')}', style: kMuted),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'إجمالي الباقة بيتكتب مرة واحدة من تاب الأعضاء. '
                      'لما نعرف نقرا عدّاد الراوتر، الرقم ده هيتحدّث لوحده.',
                      style: kMuted.copyWith(fontSize: 12),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              SectionCard(
                title: 'الشبكة المحلية',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      admin
                          ? (widget.hostRunning
                              ? 'جهازك بيستقبل تقارير الاستهلاك من باقي الموبايلات على المنفذ $kLanHttpPort.'
                              : 'سيرفر الاستهلاك مش شغال. اقفل التطبيق وافتحه تاني.')
                          : 'كل شوية التطبيق بيبعت استهلاك الموبايل ده لجهاز الأدمن وياخد منه حصته.',
                      style: kMuted,
                    ),
                    if (!admin) ...[
                      const SizedBox(height: 12),
                      AppField(
                        label: 'IP جهاز الأدمن (اختياري)',
                        hint: '192.168.1.7',
                        controller: _adminIp,
                        keyboard: TextInputType.url,
                        icon: Icons.lan_outlined,
                        ltr: true,
                      ),
                      const SizedBox(height: 12),
                      PrimaryButton(
                        label: 'زامن دلوقتي',
                        icon: Icons.sync,
                        loading: _syncing,
                        onPressed: _syncing ? null : _syncNow,
                      ),
                      if (state.lastSyncMessage != null) ...[
                        const SizedBox(height: 8),
                        Text(state.lastSyncMessage!, style: kMuted.copyWith(fontSize: 12)),
                      ],
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 14),
              SectionCard(
                title: 'وضع المحاكاة',
                child: Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'بيشغّل التطبيق على أجهزة وهمية بدل الراوتر، عشان تجرب الشاشات من غير شبكة.',
                        style: kMuted,
                      ),
                    ),
                    Switch(
                      value: state.mockRouter,
                      activeColor: AppColors.cyan,
                      onChanged: (v) => state.setMockRouter(v),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              SectionCard(
                title: 'الحساب',
                child: Column(
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.person_outline, size: 18, color: AppColors.textSecondary),
                        const SizedBox(width: 8),
                        Expanded(child: Text(me?.name ?? '', style: kBody)),
                        Pill(
                          text: admin ? 'أدمن البيت' : 'عضو',
                          color: admin ? AppColors.violet : AppColors.cyan,
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          await state.signOut();
                          if (context.mounted) Navigator.of(context).pop();
                        },
                        icon: const Icon(Icons.logout, size: 16, color: AppColors.red),
                        label: const Text('خروج',
                            style: TextStyle(fontFamily: 'Almarai', color: AppColors.red)),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              SectionCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('توب نت — الإصدار ${ltr('1.0.0')}', style: kBody),
                    const SizedBox(height: 6),
                    Text(
                      'تطبيق لإدارة استهلاك الإنترنت في البيت: حصة لكل واحد، متابعة المتصلين، '
                      'وحظر أي جهاز من الراوتر. شغال على شبكة البيت من غير إنترنت.',
                      style: kMuted.copyWith(fontSize: 12),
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
