import 'package:flutter/material.dart';
import 'package:frontend/core/constants/app_colors.dart';
import 'package:frontend/shared/animations/pressable_scale.dart';

enum AppButtonVariant {
  primary,
  secondary,
  outlined,
  danger,
  dangerOutlined,
}

/// Global primary/secondary/outlined/danger button used across all ScanX screens.
class AppButton extends StatelessWidget {
  final String text;
  final VoidCallback? onPressed;
  final AppButtonVariant variant;
  final bool isLoading;
  final IconData? icon;
  final Color? backgroundColor;
  final Color? foregroundColor;
  final double? width;
  final double height;
  final double borderRadius;

  const AppButton({
    super.key,
    required this.text,
    required this.onPressed,
    this.variant = AppButtonVariant.primary,
    this.isLoading = false,
    this.icon,
    this.backgroundColor,
    this.foregroundColor,
    this.width,
    this.height = 48,
    this.borderRadius = 12,
  });

  @override
  Widget build(BuildContext context) {
    final isOutlineStyle = variant == AppButtonVariant.outlined ||
        variant == AppButtonVariant.secondary ||
        variant == AppButtonVariant.dangerOutlined;

    final Color effectiveBg = backgroundColor ??
        switch (variant) {
          AppButtonVariant.primary => AppColors.brandBlue,
          AppButtonVariant.danger => AppColors.error,
          AppButtonVariant.secondary => AppColors.surface,
          AppButtonVariant.outlined ||
          AppButtonVariant.dangerOutlined =>
            Colors.transparent,
        };

    final Color effectiveFg = foregroundColor ??
        switch (variant) {
          AppButtonVariant.primary || AppButtonVariant.danger => AppColors.surface,
          AppButtonVariant.outlined => AppColors.brandBlue,
          AppButtonVariant.secondary => AppColors.textPrimary,
          AppButtonVariant.dangerOutlined => AppColors.error,
        };

    final Color borderColor = switch (variant) {
      AppButtonVariant.dangerOutlined => AppColors.dangerBorder,
      AppButtonVariant.secondary => AppColors.border,
      _ => effectiveFg,
    };

    return SizedBox(
      width: width ?? double.infinity,
      height: height,
      child: isOutlineStyle
          ? OutlinedButton(
              onPressed: isLoading ? null : onPressed,
              style: OutlinedButton.styleFrom(
                backgroundColor: effectiveBg,
                foregroundColor: effectiveFg,
                side: BorderSide(color: borderColor, width: 1.25),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(borderRadius),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                alignment: Alignment.center,
              ),
              child: _buildChild(effectiveFg),
            )
          : ElevatedButton(
              onPressed: isLoading ? null : onPressed,
              style: ElevatedButton.styleFrom(
                backgroundColor: effectiveBg,
                foregroundColor: effectiveFg,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(borderRadius),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                alignment: Alignment.center,
              ),
              child: _buildChild(effectiveFg),
            ),
    );
  }

  Widget _buildChild(Color color) {
    if (isLoading) {
      return SizedBox(
        width: 20,
        height: 20,
        child: CircularProgressIndicator(
          strokeWidth: 2,
          valueColor: AlwaysStoppedAnimation<Color>(color),
        ),
      );
    }

    if (icon != null) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 17, color: color),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ),
        ],
      );
    }

    return Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w700,
        color: color,
      ),
    );
  }
}

/// Rounded square icon button used in AppBars & top headers (back, search, sync, share).
class AppHeaderIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final String? tooltip;
  final Color? backgroundColor;
  final Color? iconColor;
  final double size;
  final double iconSize;
  final BoxBorder? border;

  const AppHeaderIconButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.tooltip,
    this.backgroundColor,
    this.iconColor,
    this.size = 38,
    this.iconSize = 18,
    this.border,
  });

  @override
  Widget build(BuildContext context) {
    final button = Material(
      color: backgroundColor ?? AppColors.surfaceVariant,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: size,
          height: size,
          decoration: border != null
              ? BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: border,
                )
              : null,
          alignment: Alignment.center,
          child: Icon(
            icon,
            size: iconSize,
            color: iconColor ?? AppColors.textPrimary,
          ),
        ),
      ),
    );

    if (tooltip != null && tooltip!.isNotEmpty) {
      return Tooltip(message: tooltip!, child: button);
    }
    return button;
  }
}

/// Circular tinted icon button used inside cards and bottom sheets (Call, Email, View, Close).
class AppCircleIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onPressed;
  final Color backgroundColor;
  final Color iconColor;
  final String? tooltip;
  final double size;
  final double iconSize;

  const AppCircleIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    this.backgroundColor = AppColors.surfaceVariant,
    this.iconColor = AppColors.textSecondary,
    this.tooltip,
    this.size = 34,
    this.iconSize = 16,
  });

  @override
  Widget build(BuildContext context) {
    final button = Material(
      color: backgroundColor,
      shape: const CircleBorder(),
      child: InkWell(
        onTap: onPressed,
        customBorder: const CircleBorder(),
        child: SizedBox(
          width: size,
          height: size,
          child: Icon(icon, color: iconColor, size: iconSize),
        ),
      ),
    );

    if (tooltip != null && tooltip!.isNotEmpty) {
      return Tooltip(message: tooltip!, child: button);
    }
    return button;
  }
}

/// Rounded tinted action tile used in Contact Details, Quick Sheet, and Expo Details.
class AppActionTile extends StatelessWidget {
  final IconData? icon;
  final Widget? iconWidget;
  final String label;
  final Color backgroundColor;
  final Color foregroundColor;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;

  const AppActionTile({
    super.key,
    this.icon,
    this.iconWidget,
    required this.label,
    required this.backgroundColor,
    required this.foregroundColor,
    this.onTap,
    this.padding = const EdgeInsets.symmetric(vertical: 11, horizontal: 6),
  }) : assert(icon != null || iconWidget != null,
            'Provide either icon or iconWidget');

  @override
  Widget build(BuildContext context) {
    final bool enabled = onTap != null;
    final effectiveBg = enabled ? backgroundColor : AppColors.surfaceVariant;
    final effectiveFg = enabled ? foregroundColor : AppColors.textMuted;

    return PressableScale(
      onTap: onTap,
      pressedScale: 0.95,
      child: Container(
        padding: padding,
        decoration: BoxDecoration(
          color: effectiveBg,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            iconWidget ?? Icon(icon, size: 17, color: effectiveFg),
            const SizedBox(height: 5),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: effectiveFg,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Compact pill button used in AppBars (e.g. "Folder", ".xlsx", "Map / List").
class AppPillButton extends StatelessWidget {
  final IconData? icon;
  final String label;
  final VoidCallback? onTap;
  final bool isLoading;
  final Color backgroundColor;
  final Color foregroundColor;
  final BoxBorder? border;

  const AppPillButton({
    super.key,
    this.icon,
    required this.label,
    required this.onTap,
    this.isLoading = false,
    this.backgroundColor = AppColors.surfaceVariant,
    this.foregroundColor = AppColors.textPrimary,
    this.border,
  });

  @override
  Widget build(BuildContext context) {
    return PressableScale(
      onTap: isLoading ? null : onTap,
      pressedScale: 0.96,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7.5),
        decoration: BoxDecoration(
          color: backgroundColor,
          borderRadius: BorderRadius.circular(12),
          border: border,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isLoading)
              SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: foregroundColor,
                ),
              )
            else if (icon != null)
              Icon(icon, size: 15, color: foregroundColor),
            if (isLoading || icon != null) const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: foregroundColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Consistent horizontal filter chip used across Contacts, Expos, and Admin screens.
class AppFilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const AppFilterChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? AppColors.brandBlue : AppColors.surface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? AppColors.brandBlue : AppColors.border,
          ),
          boxShadow: selected ? AppColors.cardShadow : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: selected ? Colors.white : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}
