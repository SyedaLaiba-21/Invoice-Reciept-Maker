import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/app_colors.dart';

class MainShellScreen extends StatelessWidget {
  const MainShellScreen({super.key, required this.child});
  final Widget child;
  int _selectedIndex(BuildContext context) {
    final location = GoRouterState.of(context).matchedLocation;
    if (location.startsWith('/documents')) return 1;
    if (location.startsWith('/create')) return 2;
    return 0;
  }
  @override
  Widget build(BuildContext context) {
    final selected = _selectedIndex(context);
    return Scaffold(body: child, bottomNavigationBar: SafeArea(top: false, child: Container(height: 68, decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: AppColors.lightDivider))), child: Row(children: [
      _NavItem(label: 'Home', icon: Icons.home_outlined, activeIcon: Icons.home_rounded, selected: selected == 0, onTap: () => context.go('/home')),
      _NavItem(label: 'Documents', icon: Icons.description_outlined, activeIcon: Icons.description_rounded, selected: selected == 1, onTap: () => context.go('/documents')),
      Expanded(child: InkWell(onTap: () => context.go('/create'), child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Container(width: 40, height: 40, decoration: const BoxDecoration(color: AppColors.inkBlack, shape: BoxShape.circle), child: const Icon(Icons.add_rounded, color: Colors.white, size: 26)), const SizedBox(height: 2), Text('Create', style: TextStyle(fontSize: 11, fontWeight: selected == 2 ? FontWeight.w800 : FontWeight.w600, color: selected == 2 ? AppColors.duskBlue : AppColors.textMuted))]))),
    ]))));
  }
}
class _NavItem extends StatelessWidget {
  const _NavItem({required this.label, required this.icon, required this.activeIcon, required this.selected, required this.onTap});
  final String label; final IconData icon; final IconData activeIcon; final bool selected; final VoidCallback onTap;
  @override
  Widget build(BuildContext context) { final color = selected ? AppColors.duskBlue : AppColors.textMuted; return Expanded(child: InkWell(onTap: onTap, child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(selected ? activeIcon : icon, color: color, size: 22), const SizedBox(height: 4), Text(label, style: TextStyle(color: color, fontSize: 11, fontWeight: selected ? FontWeight.w800 : FontWeight.w600))]))); }
}
