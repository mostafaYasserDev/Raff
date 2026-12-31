import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:raff/core/l10n/app_strings.dart';
import 'package:raff/core/theme/reading_mode.dart';
import 'package:raff/core/widgets/raff_ui.dart';
import 'package:raff/data/repositories/library_repository.dart';
import 'package:raff/data/repositories/settings_repository.dart';
import 'package:raff/features/reader/services/reader_color_filter.dart';
import 'package:raff/features/settings/presentation/settings_subpages.dart';

/// Simplified Apple Books–style reader settings sheet with progressive
/// disclosure chips (`contrast`, `margins`, `timer`, `more`).
class ReaderSettingsSheet extends ConsumerStatefulWidget {
  const ReaderSettingsSheet({
    super.key,
    required this.bookId,
    required this.lightingMode,
    required this.brightness,
    required this.contrast,
    required this.scrollMode,
    required this.readingDirection,
    required this.marginCropPercent,
    required this.sleepRemaining,
    required this.onLightingChanged,
    required this.onBrightnessChanged,
    required this.onContrastChanged,
    required this.onScrollModeChanged,
    required this.onDirectionChanged,
    required this.onMarginCropChanged,
    required this.onSleepTimerMinutesChanged,
    required this.onPaperPageTurnToggled,
  });

  final int bookId;
  final ReadingLightingMode lightingMode;
  final double brightness;
  final double contrast;
  final BookScrollMode scrollMode;
  final BookReadingDirection readingDirection;
  final double marginCropPercent;
  final Duration? sleepRemaining;
  final ValueChanged<ReadingLightingMode> onLightingChanged;
  final ValueChanged<double> onBrightnessChanged;
  final ValueChanged<double> onContrastChanged;
  final ValueChanged<BookScrollMode> onScrollModeChanged;
  final ValueChanged<BookReadingDirection> onDirectionChanged;
  final ValueChanged<double> onMarginCropChanged;
  final ValueChanged<int?> onSleepTimerMinutesChanged;
  final VoidCallback onPaperPageTurnToggled;

  @override
  ConsumerState<ReaderSettingsSheet> createState() =>
      _ReaderSettingsSheetState();
}

class _ReaderSettingsSheetState extends ConsumerState<ReaderSettingsSheet> {
  String? _expandedTool; // null | 'contrast' | 'margins' | 'timer'
  late ReadingLightingMode _lightingMode;
  late double _brightness;
  late double _contrast;
  late BookScrollMode _scrollMode;
  late BookReadingDirection _readingDirection;
  late double _marginCropPercent;
  Duration? _sleepRemaining;

  @override
  void initState() {
    super.initState();
    _lightingMode = widget.lightingMode;
    _brightness = widget.brightness;
    _contrast = widget.contrast;
    _scrollMode = widget.scrollMode;
    _readingDirection = widget.readingDirection;
    _marginCropPercent = widget.marginCropPercent;
    _sleepRemaining = widget.sleepRemaining;
  }

  Widget _toolChip({
    required ThemeData theme,
    required String id,
    required IconData icon,
    required String label,
    required bool isActive,
    VoidCallback? onTapOverride,
  }) {
    final isOpen = _expandedTool == id;
    final highlighted = isOpen || isActive;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap:
          onTapOverride ??
          () {
            HapticFeedback.selectionClick();
            setState(() => _expandedTool = isOpen ? null : id);
          },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: highlighted
              ? theme.colorScheme.primary.withValues(
                  alpha: isOpen ? 0.18 : 0.10,
                )
              : theme.colorScheme.surfaceContainerHighest.withValues(
                  alpha: 0.45,
                ),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isOpen
                ? theme.colorScheme.primary.withValues(alpha: 0.55)
                : Colors.transparent,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 16,
              color: highlighted
                  ? theme.colorScheme.primary
                  : theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: theme.textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: highlighted
                    ? theme.colorScheme.primary
                    : theme.colorScheme.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final theme = Theme.of(context);
    final currentSettings = ref.watch(settingsProvider);
    final isRtl = _readingDirection == BookReadingDirection.rtl;
    final contrastActive = (_contrast - 1.0).abs() > 0.01;
    final marginsActive = _marginCropPercent > 0.005;
    final timerActive = _sleepRemaining != null;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Row 1: Lighting Mode (most frequently used)
            Row(
              children: [
                for (final mode in ReadingLightingMode.values) ...[
                  if (mode != ReadingLightingMode.light)
                    const SizedBox(width: 8),
                  Expanded(
                    child: SelectablePill(
                      label: switch (mode) {
                        ReadingLightingMode.light => s.modeLight,
                        ReadingLightingMode.sepia => s.modeSepia,
                        ReadingLightingMode.dark => s.modeDark,
                      },
                      selected: _lightingMode == mode,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => _lightingMode = mode);
                        widget.onLightingChanged(mode);
                        ref
                            .read(settingsProvider.notifier)
                            .setDefaultLightingMode(mode);
                      },
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 12),

            // Row 2: Compact Brightness Slider (always visible)
            Row(
              children: [
                Icon(
                  Icons.brightness_6_rounded,
                  size: 18,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                Expanded(
                  child: Slider(
                    min: 0.40,
                    max: 1.35,
                    value: _brightness.clamp(0.40, 1.35),
                    onChanged: (v) {
                      setState(() => _brightness = v);
                      widget.onBrightnessChanged(v);
                    },
                    onChangeEnd: (v) => ref
                        .read(settingsProvider.notifier)
                        .setReaderBrightness(v),
                  ),
                ),
                InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: (_brightness - 1.0).abs() > 0.01
                      ? () {
                          setState(() => _brightness = 1.0);
                          widget.onBrightnessChanged(1.0);
                          ref
                              .read(settingsProvider.notifier)
                              .setReaderBrightness(1.0);
                        }
                      : null,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 2,
                    ),
                    child: Text(
                      '${(_brightness * 100).round()}%',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: (_brightness - 1.0).abs() > 0.01
                            ? theme.colorScheme.primary
                            : theme.colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),

            // Row 3: Scroll Mode + compact RTL/LTR icon pill on ONE row
            Row(
              children: [
                for (final sm in BookScrollMode.values) ...[
                  Expanded(
                    child: SelectablePill(
                      label: switch (sm) {
                        BookScrollMode.vertical => s.scrollVertical,
                        BookScrollMode.horizontal => s.scrollHorizontal,
                        BookScrollMode.facing => s.scrollFacing,
                      },
                      selected: _scrollMode == sm,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => _scrollMode = sm);
                        widget.onScrollModeChanged(sm);
                        ref
                            .read(libraryRepositoryProvider)
                            .updateBookPreferences(
                              bookId: widget.bookId,
                              scrollMode: sm,
                            );
                      },
                    ),
                  ),
                  const SizedBox(width: 6),
                ],
                InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () {
                    HapticFeedback.selectionClick();
                    final next = isRtl
                        ? BookReadingDirection.ltr
                        : BookReadingDirection.rtl;
                    setState(() => _readingDirection = next);
                    widget.onDirectionChanged(next);
                    ref
                        .read(libraryRepositoryProvider)
                        .updateBookPreferences(
                          bookId: widget.bookId,
                          readingDirection: next,
                        );
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainerHighest
                          .withValues(alpha: 0.55),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      isRtl ? 'RTL' : 'LTR',
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                  ),
                ),
              ],
            ),

            // Conditional compact Paper Page Turn toggle when horizontal
            AnimatedSize(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOutCubic,
              child: _scrollMode == BookScrollMode.horizontal
                  ? Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: _toolChip(
                          theme: theme,
                          id: 'turn',
                          icon: Icons.auto_stories_outlined,
                          label: s.paperPageTurn,
                          isActive: currentSettings.paperPageTurnEnabled,
                          onTapOverride: () async {
                            HapticFeedback.selectionClick();
                            await ref
                                .read(settingsProvider.notifier)
                                .setPaperPageTurnEnabled(
                                  !currentSettings.paperPageTurnEnabled,
                                );
                            widget.onPaperPageTurnToggled();
                          },
                        ),
                      ),
                    )
                  : const SizedBox.shrink(),
            ),

            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Divider(height: 1),
            ),

            // Row 4: Progressive disclosure tool chips
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.spaceBetween,
              children: [
                _toolChip(
                  theme: theme,
                  id: 'contrast',
                  icon: Icons.contrast_rounded,
                  label: contrastActive
                      ? '${s.contrast} ${(_contrast * 100).round()}%'
                      : s.contrast,
                  isActive: contrastActive,
                ),
                _toolChip(
                  theme: theme,
                  id: 'margins',
                  icon: Icons.crop_rounded,
                  label: marginsActive
                      ? '${(_marginCropPercent * 100).round()}%'
                      : (s.isArabic ? 'الهوامش' : 'Margins'),
                  isActive: marginsActive,
                ),
                _toolChip(
                  theme: theme,
                  id: 'timer',
                  icon: Icons.bedtime_outlined,
                  label: timerActive
                      ? ReaderColorFilter.formatCountdown(_sleepRemaining!)
                      : (s.isArabic ? 'مؤقت' : 'Timer'),
                  isActive: timerActive,
                ),
                _toolChip(
                  theme: theme,
                  id: 'more',
                  icon: Icons.more_horiz_rounded,
                  label: s.isArabic ? 'المزيد' : 'More',
                  isActive: false,
                  onTapOverride: () {
                    final nav = Navigator.of(context);
                    nav.pop();
                    nav.push(
                      MaterialPageRoute(
                        builder: (_) => const ReadingSettingsPage(),
                      ),
                    );
                  },
                ),
              ],
            ),

            // Smoothly expanded single-tool panel
            AnimatedSize(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              child: switch (_expandedTool) {
                'contrast' => Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Slider(
                          min: 0.65,
                          max: 1.50,
                          value: _contrast.clamp(0.65, 1.50),
                          onChanged: (v) {
                            setState(() => _contrast = v);
                            widget.onContrastChanged(v);
                          },
                          onChangeEnd: (v) => ref
                              .read(settingsProvider.notifier)
                              .setReaderContrast(v),
                        ),
                      ),
                      TextButton(
                        onPressed: () {
                          setState(() => _contrast = 1.0);
                          widget.onContrastChanged(1.0);
                          ref
                              .read(settingsProvider.notifier)
                              .setReaderContrast(1.0);
                        },
                        child: Text(s.reset),
                      ),
                    ],
                  ),
                ),
                'margins' => Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Slider(
                          min: 0.0,
                          max: 0.28,
                          divisions: 14,
                          value: _marginCropPercent,
                          onChanged: (v) {
                            setState(() => _marginCropPercent = v);
                            widget.onMarginCropChanged(v);
                          },
                          onChangeEnd: (v) => ref
                              .read(libraryRepositoryProvider)
                              .updateMarginCrop(widget.bookId, v),
                        ),
                      ),
                      Text(
                        marginsActive
                            ? '${(_marginCropPercent * 100).round()}%'
                            : s.marginCropOff,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: theme.colorScheme.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                'timer' => Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      SelectablePill(
                        label: s.sleepTimerOff,
                        selected: _sleepRemaining == null,
                        onTap: () {
                          setState(() => _sleepRemaining = null);
                          widget.onSleepTimerMinutesChanged(null);
                        },
                      ),
                      for (final mins in const [15, 30, 45, 60])
                        SelectablePill(
                          label: s.timerMinutesShort(mins),
                          selected:
                              _sleepRemaining != null &&
                              _sleepRemaining!.inSeconds > (mins - 1) * 60 &&
                              _sleepRemaining!.inSeconds <= mins * 60,
                          onTap: () {
                            setState(
                              () => _sleepRemaining = Duration(minutes: mins),
                            );
                            widget.onSleepTimerMinutesChanged(mins);
                          },
                        ),
                    ],
                  ),
                ),
                _ => const SizedBox.shrink(),
              },
            ),
          ],
        ),
      ),
    );
  }
}
