// lib/core/widgets/status_badge.dart
import 'package:flutter/material.dart';
import '../../shared/enums/document_status.dart';
import '../theme/app_colors.dart';

class StatusBadge extends StatelessWidget {
  const StatusBadge({super.key, required this.status});
  final DocumentStatus status;

  @override
  Widget build(BuildContext context) {
    final (color, bg) = _colors(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        status.displayName,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: color,
          letterSpacing: 0.3,
        ),
      ),
    );
  }

  static (Color text, Color bg) _colors(DocumentStatus s) {
    switch (s) {
      case DocumentStatus.paid:
        return (AppColors.success, const Color(0xFFE8F5E9));
      case DocumentStatus.partiallyPaid:
        return (AppColors.warning, const Color(0xFFFFF3E0));
      case DocumentStatus.overdue:
        return (AppColors.overdue, const Color(0xFFFFEBEE));
      case DocumentStatus.cancelled:
        return (const Color(0xFF757575), const Color(0xFFF5F5F5));
      case DocumentStatus.draft:
        return (AppColors.textMuted, const Color(0xFFF0F2F5));
      case DocumentStatus.unpaid:
        return (AppColors.duskBlue, const Color(0xFFE8ECF0));
      case DocumentStatus.accepted:
        return (AppColors.success, const Color(0xFFE8F5E9));
      case DocumentStatus.rejected:
        return (AppColors.error, const Color(0xFFFFEBEE));
      case DocumentStatus.converted:
        return (AppColors.prussianBlue, const Color(0xFFE3E8F0));
      case DocumentStatus.expired:
        return (AppColors.warning, const Color(0xFFFFF3E0));
      case DocumentStatus.sent:
        return (AppColors.duskBlue, const Color(0xFFE8ECF0));
    }
  }
}
