import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/app_colors.dart';

class CreateScreen extends StatelessWidget {
  const CreateScreen({super.key});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Create new')),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 16, 20, 28), children: [
        const SizedBox(height: 10),
        Center(child: Container(width: 58, height: 58, decoration: BoxDecoration(color: AppColors.inkBlack, borderRadius: BorderRadius.circular(18)), child: const Icon(Icons.add_rounded, color: Colors.white, size: 30))),
        const SizedBox(height: 18),
        Text("LET'S GET STARTED", textAlign: TextAlign.center, style: Theme.of(context).textTheme.labelSmall?.copyWith(color: AppColors.textMuted, fontWeight: FontWeight.w800, letterSpacing: 1.4)),
        const SizedBox(height: 8),
        Text('What would you like to create?', textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineSmall?.copyWith(color: AppColors.inkBlack, fontWeight: FontWeight.w800, letterSpacing: -0.6)),
        const SizedBox(height: 8),
        const Text('Choose a document type to continue.', textAlign: TextAlign.center, style: TextStyle(color: AppColors.textMuted, fontSize: 13)),
        const SizedBox(height: 28),
        _CreateTile(icon: Icons.description_outlined, title: 'Invoice', subtitle: 'Request payment from a customer', color: AppColors.invoiceBlue, iconColor: const Color(0xFF315F8E), onTap: () => context.go('/documents/invoices/new')),
        const SizedBox(height: 12),
        _CreateTile(icon: Icons.receipt_long_outlined, title: 'Receipt', subtitle: 'Record a payment received', color: AppColors.receiptGreen, iconColor: const Color(0xFF3F8065), onTap: () => context.go('/home/payments/new')),
        const SizedBox(height: 12),
        _CreateTile(icon: Icons.request_quote_outlined, title: 'Quotation', subtitle: 'Share an estimated price', color: AppColors.quoteSand, iconColor: const Color(0xFF9A7440), onTap: () => context.go('/documents/quotations/new')),
        const SizedBox(height: 22),
        Container(padding: const EdgeInsets.all(16), decoration: BoxDecoration(color: const Color(0xFFE9EEF3), borderRadius: BorderRadius.circular(16)), child: const Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Icon(Icons.lightbulb_outline, color: AppColors.duskBlue), SizedBox(width: 10), Expanded(child: Text('Quick tip\nYour documents are saved on this device. You can preview, print or share them whenever you need.', style: TextStyle(color: AppColors.duskBlue, height: 1.5, fontSize: 12))) ])),
      ]),
    );
  }
}

class _CreateTile extends StatelessWidget {
  const _CreateTile({required this.icon, required this.title, required this.subtitle, required this.color, required this.iconColor, required this.onTap});
  final IconData icon; final String title; final String subtitle; final Color color; final Color iconColor; final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Material(color: Colors.white, borderRadius: BorderRadius.circular(16), child: InkWell(onTap: onTap, borderRadius: BorderRadius.circular(16), child: Container(padding: const EdgeInsets.all(15), decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: AppColors.lightDivider)), child: Row(children: [Container(width: 48, height: 48, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(14)), child: Icon(icon, color: iconColor, size: 24)), const SizedBox(width: 14), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.inkBlack)), const SizedBox(height: 4), Text(subtitle, style: const TextStyle(fontSize: 12, color: AppColors.textMuted))])), const Icon(Icons.arrow_forward_ios_rounded, size: 16, color: AppColors.textMuted)]))));
}
