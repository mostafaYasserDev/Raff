import 'dart:async';

import 'package:flutter/material.dart';
import 'package:raff/core/l10n/app_strings.dart';
import 'package:raff/core/widgets/raff_ui.dart';

/// Shows a calm eye-rest / sleep timer expiry dialog with a 15-second
/// auto-close countdown. Returns `'close'`, `'snooze'`, or `'dismiss'`.
Future<String?> showSleepTimerExpiredDialog(BuildContext context) {
  return showDialog<String>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const _SleepTimerExpiredDialog(),
  );
}

class _SleepTimerExpiredDialog extends StatefulWidget {
  const _SleepTimerExpiredDialog();

  @override
  State<_SleepTimerExpiredDialog> createState() =>
      _SleepTimerExpiredDialogState();
}

class _SleepTimerExpiredDialogState extends State<_SleepTimerExpiredDialog> {
  int _autoCloseLeft = 15;
  Timer? _countdown;

  @override
  void initState() {
    super.initState();
    _countdown = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_autoCloseLeft <= 1) {
        timer.cancel();
        Navigator.of(context).pop('close');
        return;
      }
      setState(() => _autoCloseLeft--);
    });
  }

  @override
  void dispose() {
    _countdown?.cancel();
    super.dispose();
  }

  void _choose(String value) {
    _countdown?.cancel();
    Navigator.of(context).pop(value);
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final theme = Theme.of(context);

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Text(
        s.sleepTimerDoneTitle,
        style: theme.textTheme.titleMedium?.copyWith(
          fontWeight: FontWeight.w700,
        ),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            s.sleepTimerAutoCloseIn(_autoCloseLeft),
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 16),
          SoftActionButton(
            label: s.closeBook,
            filled: true,
            expand: true,
            padding: const EdgeInsets.symmetric(vertical: 11),
            onPressed: () => _choose('close'),
          ),
          const SizedBox(height: 8),
          SoftActionButton(
            label: s.snoozeTenMinutes,
            tone: SoftButtonTone.secondary,
            expand: true,
            padding: const EdgeInsets.symmetric(vertical: 10),
            onPressed: () => _choose('snooze'),
          ),
          const SizedBox(height: 8),
          SoftActionButton(
            label: s.dismissAndContinue,
            tone: SoftButtonTone.neutral,
            expand: true,
            padding: const EdgeInsets.symmetric(vertical: 10),
            onPressed: () => _choose('dismiss'),
          ),
        ],
      ),
    );
  }
}
