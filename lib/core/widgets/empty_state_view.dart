import 'package:flutter/material.dart';
import 'package:raff/core/theme/app_theme.dart';
import 'package:raff/core/widgets/motion_widgets.dart';
import 'package:raff/core/widgets/raff_ui.dart';

class EmptyStateView extends StatelessWidget {
  const EmptyStateView({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.primaryAction,
    this.secondaryAction,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? primaryAction;
  final Widget? secondaryAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 32),
        child: StaggeredEntrance(
          offsetY: 14,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SquircleIconBadge(
                icon: icon,
                color: theme.colorScheme.primary,
                size: 74,
                iconSize: 34,
              ),
              const SizedBox(height: 18),
              Text(
                title,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontFeatures: AppTheme.swashFeatures,
                ),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 8),
                Text(
                  subtitle!,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
              if (primaryAction != null) ...[
                const SizedBox(height: 22),
                primaryAction!,
              ],
              if (secondaryAction != null) ...[
                const SizedBox(height: 10),
                secondaryAction!,
              ],
            ],
          ),
        ),
      ),
    );
  }
}
