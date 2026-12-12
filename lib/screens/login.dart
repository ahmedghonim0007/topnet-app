import 'package:flutter/material.dart';
import 'package:hasatelnet/gov.dart';
import 'package:hasatelnet/models.dart';
import 'package:hasatelnet/store.dart';
import 'package:hasatelnet/theme.dart';
import 'package:hasatelnet/widgets/brand_mark.dart';
import 'package:hasatelnet/widgets/ui.dart';

import 'register.dart';

class LoginScreen extends StatefulWidget {
  final AppState state;
  const LoginScreen({super.key, required this.state});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _landline = TextEditingController();
  final _password = TextEditingController();
  String _govCode = '2';
  List<Account> _found = const [];
  Account? _selected;
  bool _searched = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _landline.dispose();
    _password.dispose();
    super.dispose();
  }

  void _search() {
    final accounts = widget.state.accountsForHousehold(_govCode, _landline.text);
    setState(() {
      _found = accounts;
      _searched = true;
      _selected = accounts.length == 1 ? accounts.first : null;
      _error = accounts.isEmpty ? 'مفيش حساب بالرقم ده. اعمل حساب جديد.' : null;
    });
  }

  Future<void> _login() async {
    final account = _selected;
    if (account == null) {
      setState(() => _error = 'اختار اسمك من القائمة');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final result = await widget.state.login(account: account, password: _password.text);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = result.ok ? null : result.error;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
          children: [
            const Center(child: BrandMark(size: 96)),
            const SizedBox(height: 18),
            const Text('توب نت', textAlign: TextAlign.center, style: kH1),
            const SizedBox(height: 6),
            const Text('اعرف استهلاكك، وحصة كل واحد في البيت',
                textAlign: TextAlign.center, style: kMuted),
            const SizedBox(height: 26),
            SectionCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('ادخل بحسابك', style: kH2),
                  const SizedBox(height: 16),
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
                                  onChanged: (v) {
                                    if (v == null) return;
                                    setState(() {
                                      _govCode = v;
                                      _searched = false;
                                      _found = const [];
                                      _selected = null;
                                    });
                                  },
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    height: 46,
                    child: OutlinedButton.icon(
                      onPressed: _search,
                      icon: const Icon(Icons.search, size: 18, color: AppColors.cyan),
                      label: const Text('دور على حسابك',
                          style: TextStyle(fontFamily: 'Almarai', color: AppColors.cyan)),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: AppColors.cyan),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                    ),
                  ),
                  if (_found.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    const Text('مين انت؟', style: kMuted),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _found
                          .map((a) => ChoiceChip(
                                label: Text(a.name,
                                    style: const TextStyle(fontFamily: 'Almarai', fontSize: 13)),
                                selected: _selected?.id == a.id,
                                onSelected: (_) => setState(() {
                                  _selected = a;
                                  _error = null;
                                }),
                                selectedColor: AppColors.violet.withOpacity(0.3),
                                backgroundColor: AppColors.surface,
                              ))
                          .toList(),
                    ),
                  ],
                  const SizedBox(height: 16),
                  AppField(
                    label: 'كلمة السر',
                    controller: _password,
                    obscure: true,
                    icon: Icons.lock_outline,
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    NoticeBanner(message: _error!, color: AppColors.red, icon: Icons.error_outline),
                  ],
                  const SizedBox(height: 18),
                  PrimaryButton(
                    label: 'دخول',
                    icon: Icons.login,
                    loading: _busy,
                    onPressed: _selected == null || _busy ? null : _login,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => RegisterScreen(state: widget.state)),
              ),
              child: const Text('مفيش حساب؟ سجّل حساب جديد',
                  style: TextStyle(fontFamily: 'Almarai', color: AppColors.cyan)),
            ),
            if (_searched && _found.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  'لو البيت ده لسه مش متسجل، أول واحد بيسجل بيبقى أدمن البيت.',
                  textAlign: TextAlign.center,
                  style: kMuted.copyWith(fontSize: 12),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
