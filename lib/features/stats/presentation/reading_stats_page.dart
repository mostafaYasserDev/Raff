import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:raff/core/l10n/app_strings.dart';
import 'package:raff/core/theme/app_theme.dart';
import 'package:raff/core/widgets/raff_ui.dart';
import 'package:raff/data/repositories/library_repository.dart';
import 'package:raff/data/repositories/settings_repository.dart';
import 'package:raff/features/stats/services/reading_stats_service.dart';

/// Calm, distraction-free reading statistics page.
class ReadingStatsPage extends ConsumerWidget {
  const ReadingStatsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = AppStrings.of(context);
    final theme = Theme.of(context);
    final settings = ref.watch(settingsProvider);
    final booksAsync = ref.watch(allBooksProvider);

    final completedCount = booksAsync.maybeWhen(
      data: (books) => books
          .where((b) => b.pageCount > 0 && b.lastPage >= b.pageCount)
          .length,
      orElse: () => 0,
    );

    final map = ReadingStatsService.decodeMap(settings.readingStatsJson);
    final summary = ReadingStatsService.computeSummary(
      map,
      completedBooksThisYear: completedCount,
      yearlyGoalBooks: settings.yearlyGoalBooks,
    );

    final maxPages7 = math.max(
      1,
      summary.last7Days.map((e) => e.pages).fold<int>(0, math.max),
    );
    final maxMinutes7 = math.max(
      1,
      summary.last7Days.map((e) => e.minutes).fold<int>(0, math.max),
    );
    final useMinutesChart = summary.last7Days.every((e) => e.pages == 0);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          s.isArabic ? 'إحصائيات القراءة' : 'Reading Stats',
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w800,
            fontFeatures: AppTheme.swashFeatures,
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
        children: [
          // Today summary
          InsetGroupedCard(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                s.isArabic ? 'اليوم' : 'Today',
                style: theme.textTheme.labelLarge?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _StatTile(
                      value: '${summary.todayMinutes}',
                      label: s.isArabic ? 'دقيقة قراءة' : 'Minutes',
                      icon: Icons.schedule_rounded,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _StatTile(
                      value: '${summary.todayPages}',
                      label: s.isArabic ? 'صفحة مقروءة' : 'Pages',
                      icon: Icons.menu_book_rounded,
                      color: const Color(0xFF4A78A8),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Streak card
          InsetGroupedCard(
            padding: const EdgeInsets.all(16),
            children: [
              Row(
                children: [
                  const SquircleIconBadge(
                    icon: Icons.local_fire_department_rounded,
                    color: Color(0xFFC96F3B),
                    size: 40,
                    iconSize: 22,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          s.isArabic
                              ? 'سلسلة القراءة: ${summary.currentStreakDays} يوم'
                              : 'Streak: ${summary.currentStreakDays} days',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          s.isArabic
                              ? 'أطول سلسلة: ${summary.longestStreakDays} يوم • الإجمالي: ${summary.totalMinutesAllTime} د'
                              : 'Longest: ${summary.longestStreakDays}d • Total: ${summary.totalMinutesAllTime}m',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Last 7 days mini bar chart
          InsetGroupedCard(
            padding: const EdgeInsets.all(16),
            children: [
              Row(
                children: [
                  Text(
                    s.isArabic ? 'آخر 7 أيام' : 'Last 7 days',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    useMinutesChart
                        ? (s.isArabic ? 'بالدقائق' : 'Minutes')
                        : (s.isArabic ? 'بالصفحات' : 'Pages'),
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
              const SizedBox(height: 18),
              SizedBox(
                height: 112,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (int i = 0; i < summary.last7Days.length; i++)
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: _DayBar(
                            value: useMinutesChart
                                ? summary.last7Days[i].minutes
                                : summary.last7Days[i].pages,
                            maxValue: useMinutesChart ? maxMinutes7 : maxPages7,
                            label: summary.last7Days[i].dateKey.substring(8),
                            isToday: i == summary.last7Days.length - 1,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Optional yearly reading goal
          InsetGroupedCard(
            padding: const EdgeInsets.all(16),
            children: [
              Row(
                children: [
                  const SquircleIconBadge(
                    icon: Icons.flag_outlined,
                    color: Color(0xFF5D8A68),
                    size: 34,
                    iconSize: 18,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      s.isArabic
                          ? 'الهدف السنوي (اختياري)'
                          : 'Yearly goal (optional)',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Switch.adaptive(
                    value: settings.yearlyGoalBooks > 0,
                    onChanged: (on) {
                      ref
                          .read(settingsProvider.notifier)
                          .setYearlyGoalBooks(on ? 12 : 0);
                    },
                  ),
                ],
              ),
              if (settings.yearlyGoalBooks > 0) ...[
                const SizedBox(height: 12),
                LinearProgressIndicator(
                  value: summary.yearlyGoalProgress,
                  minHeight: 8,
                  borderRadius: BorderRadius.circular(8),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Text(
                      s.isArabic
                          ? 'أنهيت ${summary.completedBooksThisYear} من ${settings.yearlyGoalBooks} كتاب'
                          : '${summary.completedBooksThisYear} of ${settings.yearlyGoalBooks} books completed',
                      style: theme.textTheme.bodySmall,
                    ),
                    const Spacer(),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.remove_circle_outline, size: 20),
                      onPressed: settings.yearlyGoalBooks > 1
                          ? () => ref
                                .read(settingsProvider.notifier)
                                .setYearlyGoalBooks(
                                  settings.yearlyGoalBooks - 1,
                                )
                          : null,
                    ),
                    Text(
                      '${settings.yearlyGoalBooks}',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.add_circle_outline, size: 20),
                      onPressed: () => ref
                          .read(settingsProvider.notifier)
                          .setYearlyGoalBooks(settings.yearlyGoalBooks + 1),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.value,
    required this.label,
    required this.icon,
    required this.color,
  });

  final String value;
  final String label;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(height: 8),
          Text(
            value,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w800,
              color: theme.colorScheme.onSurface,
            ),
          ),
          Text(label, style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }
}

class _DayBar extends StatelessWidget {
  const _DayBar({
    required this.value,
    required this.maxValue,
    required this.label,
    required this.isToday,
  });

  final int value;
  final int maxValue;
  final String label;
  final bool isToday;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ratio = (value / math.max(1, maxValue)).clamp(0.0, 1.0);
    final barHeight = math.max(6.0, ratio * 74.0);
    return Column(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        if (value > 0)
          Text(
            '$value',
            style: theme.textTheme.labelSmall?.copyWith(
              fontSize: 9,
              fontWeight: FontWeight.w700,
            ),
          ),
        const SizedBox(height: 3),
        AnimatedContainer(
          duration: const Duration(milliseconds: 280),
          height: barHeight,
          decoration: BoxDecoration(
            color: value == 0
                ? theme.colorScheme.outlineVariant.withValues(alpha: 0.35)
                : isToday
                ? theme.colorScheme.primary
                : theme.colorScheme.primary.withValues(alpha: 0.50),
            borderRadius: BorderRadius.circular(6),
          ),
        ),
        const SizedBox(height: 5),
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            fontSize: 10,
            fontWeight: isToday ? FontWeight.w800 : FontWeight.w500,
          ),
        ),
      ],
    );
  }
}
