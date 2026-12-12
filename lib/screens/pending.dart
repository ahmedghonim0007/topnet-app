import 'package:flutter/material.dart';
import 'package:hasatelnet/store.dart';
import 'package:hasatelnet/theme.dart';
import 'package:hasatelnet/widgets/ui.dart';

/// عضو لسه مستني موافقة أدمن البيت.
class PendingScreen extends StatelessWidget {
  final AppState state;
  const PendingScreen({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final me = state.me;
    final home = state.home;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.hourglass_top_rounded, size: 64, color: AppColors.amber),
              const SizedBox(height: 18),
              Text('أهلاً ${me?.name ?? ''}', style: kH1, textAlign: TextAlign.center),
              const SizedBox(height: 10),
              const Text(
                'حسابك اتسجل، ومستني موافقة أدمن البيت. أول ما يوافق، التطبيق هيفتح لك تلقائي.',
                textAlign: TextAlign.center,
                style: kMuted,
              ),
              const SizedBox(height: 18),
              SectionCard(
                child: Row(
                  children: [
                    const Icon(Icons.home_outlined, color: AppColors.cyan, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'بيت رقم ${home?.landline ?? ''} — محافظة ${home?.govCode ?? ''}',
                        style: kBody,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 22),
              PrimaryButton(
                label: 'اتأكد تاني',
                icon: Icons.refresh,
                onPressed: () => state.notify(),
              ),
              TextButton(
                onPressed: () => state.signOut(),
                child: const Text('خروج', style: TextStyle(fontFamily: 'Almarai', color: AppColors.textSecondary)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
