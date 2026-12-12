import 'package:flutter/material.dart';
import 'package:hasatelnet/format.dart';
import 'package:hasatelnet/models.dart';
import 'package:hasatelnet/store.dart';
import 'package:hasatelnet/theme.dart';
import 'package:hasatelnet/widgets/gauge.dart';
import 'package:hasatelnet/widgets/ui.dart';

class MembersTab extends StatelessWidget {
  final AppState state;
  const MembersTab({super.key, required this.state});

  Future<void> _editQuota(BuildContext context, Account account) async {
    final controller = TextEditingController(
      text: account.quotaBytes > 0 ? fmtGb(account.quotaBytes) : '',
    );
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: Text('حصة ${account.name}', style: kH2),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('اكتب الحصة بالجيجا (0 يعني من غير حد)', style: kMuted),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              autofocus: true,
              style: const TextStyle(fontFamily: 'Almarai', color: AppColors.textPrimary),
              decoration: const InputDecoration(
                suffixText: 'جيجا',
                filled: true,
                fillColor: AppColors.surfaceHigh,
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('إلغاء', style: TextStyle(fontFamily: 'Almarai')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: const Text('حفظ',
                style: TextStyle(fontFamily: 'Almarai', color: AppColors.cyan)),
          ),
        ],
      ),
    );
    if (result == null) return;
    final gb = double.tryParse(result.trim()) ?? 0;
    await state.setQuota(account, (gb * kGb).round());
  }

  Future<void> _editPlan(BuildContext context) async {
    final home = state.home;
    if (home == null) return;
    final controller =
        TextEditingController(text: home.planTotalBytes > 0 ? fmtGb(home.planTotalBytes) : '');
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('إجمالي باقة البيت', style: kH2),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('اكتب إجمالي الباقة بالجيجا زي ما هي في اشتراك اتصالات.',
                style: kMuted),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              autofocus: true,
              style: const TextStyle(fontFamily: 'Almarai', color: AppColors.textPrimary),
              decoration: const InputDecoration(
                suffixText: 'جيجا',
                filled: true,
                fillColor: AppColors.surfaceHigh,
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('إلغاء', style: TextStyle(fontFamily: 'Almarai')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: const Text('حفظ',
                style: TextStyle(fontFamily: 'Almarai', color: AppColors.cyan)),
          ),
        ],
      ),
    );
    if (result == null) return;
    final gb = double.tryParse(result.trim()) ?? 0;
    await state.setPlanTotal((gb * kGb).round());
  }

  Future<void> _editRenewalDay(BuildContext context) async {
    final home = state.home;
    if (home == null) return;
    final day = await showDialog<int>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('يوم التجديد', style: kH2),
        content: SizedBox(
          height: 240,
          width: 200,
          child: ListView.builder(
            itemCount: 28,
            itemBuilder: (context, i) => ListTile(
              title: Text('${i + 1}', style: kBody),
              trailing: home.renewalDay == i + 1
                  ? const Icon(Icons.check, color: AppColors.cyan)
                  : null,
              onTap: () => Navigator.pop(context, i + 1),
            ),
          ),
        ),
      ),
    );
    if (day != null) await state.setRenewalDay(day);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: state,
      builder: (context, _) {
        final me = state.me;
        final home = state.home;
        if (me == null || home == null) {
          return const Center(child: CircularProgressIndicator());
        }
        final admin = me.isAdmin;
        final members = state.householdAccounts;
        final pending = state.pendingMembers;

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(admin ? 'أعضاء البيت' : 'حسابي والبيت', style: kH1),
                ),
                Pill(text: '${members.length} أفراد', color: AppColors.cyan),
              ],
            ),
            const SizedBox(height: 14),
            SectionCard(
              title: 'الباقة والتجديد',
              trailing: admin
                  ? TextButton(
                      onPressed: () => _editPlan(context),
                      child: const Text('تعديل',
                          style: TextStyle(fontFamily: 'Almarai', color: AppColors.cyan)),
                    )
                  : null,
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              home.planTotalBytes > 0
                                  ? '${fmtGb(home.planTotalBytes)} جيجا'
                                  : 'مش متحددة',
                              style: const TextStyle(
                                  fontFamily: 'Almarai',
                                  fontSize: 22,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.textPrimary),
                            ),
                            Text('إجمالي الباقة', style: kMuted),
                          ],
                        ),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(fmtBytes(state.householdUsedBytes),
                                style: const TextStyle(
                                    fontFamily: 'Almarai',
                                    fontSize: 22,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.cyan)),
                            Text('مستهلك من البيت', style: kMuted),
                          ],
                        ),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(fmtShortDate(state.cycleEndDate),
                                style: const TextStyle(
                                    fontFamily: 'Almarai',
                                    fontSize: 18,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.textPrimary)),
                            Text('التجديد الجاي', style: kMuted),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  UsageBar(value: state.planUsedRatio, height: 10),
                  if (admin) ...[
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => _editRenewalDay(context),
                            icon: const Icon(Icons.event_repeat, size: 16, color: AppColors.cyan),
                            label: Text('يوم ${home.renewalDay}',
                                style: const TextStyle(
                                    fontFamily: 'Almarai', color: AppColors.cyan)),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () async {
                              await state.renewNow();
                              if (context.mounted) {
                                showSnack(context, 'اتجددت الدورة واتصفّر الاستهلاك');
                              }
                            },
                            icon: const Icon(Icons.restart_alt, size: 16, color: AppColors.teal),
                            label: const Text('جدد دلوقتي',
                                style: TextStyle(fontFamily: 'Almarai', color: AppColors.teal)),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            if (admin && pending.isNotEmpty) ...[
              const SizedBox(height: 14),
              SectionCard(
                title: 'طلبات مستنية موافقتك',
                child: Column(
                  children: [
                    for (final a in pending)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Row(
                          children: [
                            CircleAvatar(
                              backgroundColor: AppColors.violet.withOpacity(0.25),
                              child: Text(a.name.characters.first,
                                  style: const TextStyle(
                                      fontFamily: 'Almarai', color: AppColors.textPrimary)),
                            ),
                            const SizedBox(width: 10),
                            Expanded(child: Text(a.name, style: kBody)),
                            IconButton(
                              tooltip: 'موافقة',
                              onPressed: () => state.approve(a, true),
                              icon: const Icon(Icons.check_circle, color: AppColors.green),
                            ),
                            IconButton(
                              tooltip: 'رفض',
                              onPressed: () => state.removeMember(a),
                              icon: const Icon(Icons.cancel, color: AppColors.red),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 14),
            SectionCard(
              title: 'الأفراد',
              child: Column(
                children: [
                  for (final a in members)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: _MemberRow(
                        account: a,
                        state: state,
                        isMe: a.id == me.id,
                        admin: admin,
                        online: state.isMemberOnline(a),
                        onQuota: () => _editQuota(context, a),
                      ),
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _MemberRow extends StatelessWidget {
  final Account account;
  final AppState state;
  final bool isMe;
  final bool admin;
  final bool online;
  final VoidCallback onQuota;

  const _MemberRow({
    required this.account,
    required this.state,
    required this.isMe,
    required this.admin,
    required this.online,
    required this.onQuota,
  });

  @override
  Widget build(BuildContext context) {
    final ratio = account.usedRatio;
    final color = account.quotaDone
        ? AppColors.red
        : (ratio > 0.8 ? AppColors.amber : AppColors.cyan);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 36,
              height: 36,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [AppColors.violet, AppColors.cyan]),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Text(
                account.name.isEmpty ? '؟' : account.name.characters.first,
                style: const TextStyle(
                    fontFamily: 'Almarai',
                    fontWeight: FontWeight.w800,
                    color: Colors.white),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(account.name, style: kBody.copyWith(fontWeight: FontWeight.w700)),
                      if (isMe) ...[
                        const SizedBox(width: 6),
                        const Pill(text: 'انت', color: AppColors.teal),
                      ],
                      if (account.isAdmin) ...[
                        const SizedBox(width: 6),
                        const Pill(text: 'أدمن', color: AppColors.violet),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    account.quotaBytes > 0
                        ? '${fmtBytes(account.usedBytes)} من ${fmtGb(account.quotaBytes)} جيجا · فاضل ${fmtBytes(account.remainingBytes)}'
                        : '${fmtBytes(account.usedBytes)} · من غير حصة',
                    style: kMuted.copyWith(fontSize: 12),
                  ),
                ],
              ),
            ),
            Pill(
              text: account.quotaDone
                  ? 'خلص'
                  : (online ? 'متصل' : 'مش متصل'),
              color: account.quotaDone
                  ? AppColors.red
                  : (online ? AppColors.green : AppColors.textSecondary),
              icon: account.quotaDone ? Icons.timer_off_outlined : null,
            ),
          ],
        ),
        const SizedBox(height: 8),
        UsageBar(value: account.quotaBytes > 0 ? ratio : 0, color: color),
        if (admin && !isMe)
          Row(
            children: [
              TextButton(
                onPressed: onQuota,
                child: const Text('تعديل الحصة',
                    style: TextStyle(fontFamily: 'Almarai', fontSize: 12, color: AppColors.cyan)),
              ),
              TextButton(
                onPressed: () async {
                  account.usedBytes = 0;
                  await state.save();
                  state.notify();
                },
                child: const Text('تصفير الاستهلاك',
                    style: TextStyle(fontFamily: 'Almarai', fontSize: 12, color: AppColors.teal)),
              ),
              const Spacer(),
              IconButton(
                tooltip: 'حذف العضو',
                onPressed: () => state.removeMember(account),
                icon: const Icon(Icons.delete_outline, size: 18, color: AppColors.textSecondary),
              ),
            ],
          ),
      ],
    );
  }
}
