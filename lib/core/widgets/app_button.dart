// lib/core/widgets/app_button.dart
import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

/// Primary action button with double-tap guard
class AppButton extends StatefulWidget {
  const AppButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.isLoading = false,
    this.isDestructive = false,
    this.icon,
    this.fullWidth = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool isLoading;
  final bool isDestructive;
  final IconData? icon;
  final bool fullWidth;

  @override
  State<AppButton> createState() => _AppButtonState();
}

class _AppButtonState extends State<AppButton> {
  bool _submitting = false;

  Future<void> _handlePress() async {
    if (_submitting || widget.isLoading || widget.onPressed == null) return;
    setState(() => _submitting = true);
    try {
      widget.onPressed!();
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDisabled = widget.onPressed == null || widget.isLoading || _submitting;
    final color = widget.isDestructive ? AppColors.error : AppColors.duskBlue;

    Widget child = widget.isLoading || _submitting
        ? SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white.withAlpha(220)),
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.icon != null) ...[
                Icon(widget.icon, size: 18),
                const SizedBox(width: 8),
              ],
              Text(widget.label),
            ],
          );

    final button = ElevatedButton(
      onPressed: isDisabled ? null : _handlePress,
      style: ElevatedButton.styleFrom(
        backgroundColor: color,
        foregroundColor: Colors.white,
        disabledBackgroundColor: color.withAlpha(100),
        minimumSize: widget.fullWidth ? const Size(double.infinity, 48) : const Size(0, 48),
      ),
      child: child,
    );

    return button;
  }
}

class AppOutlineButton extends StatelessWidget {
  const AppOutlineButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.fullWidth = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool fullWidth;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: onPressed,
      icon: icon != null ? Icon(icon, size: 18) : const SizedBox.shrink(),
      label: Text(label),
      style: OutlinedButton.styleFrom(
        minimumSize: fullWidth ? const Size(double.infinity, 48) : const Size(0, 48),
      ),
    );
  }
}
