import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/app_colors.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.lightBackground,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(26, 24, 26, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Row(children: [
                Container(width: 38, height: 38, alignment: Alignment.center,
                  decoration: BoxDecoration(color: AppColors.inkBlack, borderRadius: BorderRadius.circular(12)),
                  child: const Text('IP', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800))),
                const SizedBox(width: 10),
                const Text('InvoicePro', style: TextStyle(color: AppColors.inkBlack, fontSize: 18, fontWeight: FontWeight.w800)),
              ]),
              const Spacer(),
              Container(
                width: 190, height: 190,
                decoration: BoxDecoration(color: const Color(0xFFE9EEF3), borderRadius: BorderRadius.circular(34)),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Container(
                      width: 105,
                      height: 132,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x180D1B2A),
                            blurRadius: 18,
                            offset: Offset(0, 8),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 42,
                            height: 7,
                            decoration: BoxDecoration(
                              color: AppColors.inkBlack,
                              borderRadius: BorderRadius.circular(5),
                            ),
                          ),
                          const SizedBox(height: 15),
                          ...List.generate(
                            4,
                            (i) => Padding(
                              padding: const EdgeInsets.only(bottom: 9),
                              child: Container(
                                height: 4,
                                width: i == 3 ? 38 : 70,
                                decoration: BoxDecoration(
                                  color: const Color(0xFFDCE2E9),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ),
                            ),
                          ),
                          const Spacer(),
                          Container(
                            height: 15,
                            decoration: BoxDecoration(
                              color: AppColors.invoiceBlue,
                              borderRadius: BorderRadius.circular(5),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Positioned(
                      right: 27,
                      bottom: 28,
                      child: Container(
                        width: 42,
                        height: 42,
                        decoration: const BoxDecoration(
                          color: AppColors.inkBlack,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.check_rounded,
                          color: Colors.white,
                          size: 24,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 34),
              const Text('Simple invoices.\nBetter business.', textAlign: TextAlign.center, style: TextStyle(fontSize: 29, height: 1.15, letterSpacing: -0.8, fontWeight: FontWeight.w800, color: AppColors.inkBlack)),
              const SizedBox(height: 14),
              const Text('Create invoices, record payments and manage your business — all in one place, even offline.', textAlign: TextAlign.center, style: TextStyle(fontSize: 14, height: 1.6, color: AppColors.textMuted)),
              const Spacer(),
              SizedBox(width: double.infinity, height: 54, child: ElevatedButton(onPressed: () => context.go('/onboarding/business-profile'), child: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [Text('Get started'), SizedBox(width: 9), Icon(Icons.arrow_forward_rounded, size: 18)]))),
              const SizedBox(height: 14),
              const Text('Works offline · Your data stays on your device', style: TextStyle(fontSize: 11, color: AppColors.textMuted)),
            ],
          ),
        ),
      ),
    );
  }
}
