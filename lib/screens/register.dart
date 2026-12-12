import 'package:flutter/material.dart';
import 'package:hasatelnet/auth.dart';
import 'package:hasatelnet/gov.dart';
import 'package:hasatelnet/store.dart';
import 'package:hasatelnet/theme.dart';
import 'package:hasatelnet/widgets/ui.dart';

class RegisterScreen extends StatefulWidget {
  final AppState state;
  const RegisterScreen({super.key, required this.state});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _name = TextEditingController();
  final _landline = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  String _govCode = '2';
  String _plan = 'home';
  bool _busy = false;
  String? _error;
  PasswordCheck _strength = const PasswordCheck(false, null, 0);

  @override
  void dispose() {
    _name.dispose();
    _landline.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _error = null;
      _busy = true;
    });
    if (_password.text != _confirm.text) {
      setState(() {
        _busy = false;
        _error = 'كلمة السر والتأكيد مش زي بعض';
      });
      return;
    }
    final result = await widget.state.register(
      name: _name.text,
      landline: _landline.text,
      govCode: _govCode,
      password: _password.text,
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = result.ok ? null : result.error;
    });
    if (result.ok) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final householdExists =
        widget.state.accountsForHousehold(_govCode, _landline.text).isNotEmpty;
    return Scaffold(
      appBar: AppBar(title: const Text('حساب جديد', style: kH2)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [AppColors.violet, AppColors.cyan]),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: const Icon(Icons.person_add_alt_1, size: 20, color: Colors.white),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('اعمل حسابك في بيتك', style: kH1),
                    SizedBox(height: 2),
                    Text('حسابك لوحدك، ومحمي بكلمة سر', style: kMuted),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          SectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('بيانات الحساب', style: kH2),
                const SizedBox(height: 14),
                AppField(
                  label: 'اسمك',
                  hint: 'مثال: أحمد',
                  controller: _name,
                  icon: Icons.person_outline,
                ),
                const SizedBox(height: 14),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 2,
                      child: AppField(
                        label: 'الرقم الأرضي',
                        hint: '23456789',
                        controller: _landline,
                        keyboard: TextInputType.phone,
                        icon: Icons.phone_outlined,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('كود المحافظة', style: kMuted),
                          const SizedBox(height: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            decoration: BoxDecoration(
                              color: AppColors.surface,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: DropdownButtonHideUnderline(
                              child: DropdownButton<String>(
                                value: _govCode,
                                isExpanded: true,
                                dropdownColor: AppColors.surfaceHigh,
                                iconEnabledColor: AppColors.textSecondary,
                                style: const TextStyle(
                                    fontFamily: 'Almarai', color: AppColors.textPrimary),
                                items: kGovernorates
                                    .map((g) => DropdownMenuItem(
                                          value: g.code,
                                          child: Text('${g.name} (${g.code})',
                                              style: const TextStyle(
                                                  fontFamily: 'Almarai', fontSize: 13)),
                                        ))
                                    .toList(),
                                onChanged: (v) => setState(() => _govCode = v ?? _govCode),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const Text('نوع الاشتراك', style: kMuted),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    ChoiceChip(
                      label: const Text('إنترنت منزلي',
                          style: TextStyle(fontFamily: 'Almarai', fontSize: 13)),
                      selected: _plan == 'home',
                      onSelected: (_) => setState(() => _plan = 'home'),
                      selectedColor: AppColors.cyan.withOpacity(0.25),
                      backgroundColor: AppColors.surface,
                    ),
                    ChoiceChip(
                      label: const Text('إنترنت موبايل (قريبًا)',
                          style: TextStyle(fontFamily: 'Almarai', fontSize: 13)),
                      selected: false,
                      onSelected: null,
                      backgroundColor: AppColors.surface,
                    ),
                  ],
                ),
                if (householdExists) ...[
                  const SizedBox(height: 14),
                  const NoticeBanner(
                    message:
                        'الرقم ده متسجل قبل كده، فحسابك هيتضاف للبيت كعضو وبعدها الأدمن يوافق عليه.',
                    icon: Icons.group_add_outlined,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),
          SectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('حماية الحساب', style: kH2),
                const SizedBox(height: 6),
                const Text('8 حروف على الأقل، فيهم حروف وأرقام.', style: kMuted),
                const SizedBox(height: 14),
                AppField(
                  label: 'كلمة السر',
                  controller: _password,
                  obscure: true,
                  icon: Icons.lock_outline,
                  onChanged: (v) => setState(() => _strength = checkPassword(v)),
                ),
                const SizedBox(height: 8),
                StrengthBar(strength: _strength.strength),
                const SizedBox(height: 14),
                AppField(
                  label: 'تأكيد كلمة السر',
                  controller: _confirm,
                  obscure: true,
                  icon: Icons.lock_outline,
                ),
                if (_error != null) ...[
                  const SizedBox(height: 14),
                  NoticeBanner(
                      message: _error!, color: AppColors.red, icon: Icons.error_outline),
                ],
                const SizedBox(height: 18),
                PrimaryButton(
                  label: 'سجّل الحساب',
                  icon: Icons.person_add_alt,
                  loading: _busy,
                  onPressed: _busy ? null : _submit,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class StrengthBar extends StatelessWidget {
  final int strength;
  const StrengthBar({super.key, required this.strength});

  @override
  Widget build(BuildContext context) {
    const labels = ['', 'ضعيفة', 'متوسطة', 'قوية', 'قوية جدًا'];
    final color = strength >= 3
        ? AppColors.green
        : (strength == 2 ? AppColors.amber : AppColors.red);
    return Row(
      children: [
        for (var i = 1; i <= 4; i++)
          Expanded(
            child: Container(
              height: 5,
              margin: const EdgeInsets.only(left: 4),
              decoration: BoxDecoration(
                color: i <= strength ? color : AppColors.surfaceHigh,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
        const SizedBox(width: 8),
        SizedBox(
          width: 64,
          child: Text(strength == 0 ? '' : labels[strength],
              textAlign: TextAlign.left,
              style: TextStyle(fontFamily: 'Almarai', fontSize: 11, color: color)),
        ),
      ],
    );
  }
}
