import 'dart:convert';
import 'dart:math' as math;

import 'package:raff/features/stats/models/reading_stats.dart';

/// Pure, lightweight reading stats engine stored as compact JSON inside
/// `SharedPreferences` (zero DB migration, syncs naturally with `.raff`).
class ReadingStatsService {
  const ReadingStatsService._();

  static String dateKeyOf(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static Map<String, DailyReadingEntry> decodeMap(String? rawJson) {
    if (rawJson == null || rawJson.trim().isEmpty) {
      return <String, DailyReadingEntry>{};
    }
    try {
      final decoded = jsonDecode(rawJson) as Map<String, dynamic>;
      final out = <String, DailyReadingEntry>{};
      for (final e in decoded.entries) {
        if (e.value is Map<String, dynamic>) {
          out[e.key] = DailyReadingEntry.fromJson(
            e.key,
            e.value as Map<String, dynamic>,
          );
        }
      }
      return out;
    } catch (_) {
      return <String, DailyReadingEntry>{};
    }
  }

  static String encodeMap(Map<String, DailyReadingEntry> map) {
    final pruned = <String, dynamic>{};
    final keys = map.keys.toList()..sort();
    // Keep up to 420 days (~14 months) to stay tiny (< 8 KB) forever.
    final start = keys.length > 420 ? keys.length - 420 : 0;
    for (int i = start; i < keys.length; i++) {
      final k = keys[i];
      pruned[k] = map[k]!.toJson();
    }
    return jsonEncode(pruned);
  }

  static Map<String, DailyReadingEntry> addProgress(
    Map<String, DailyReadingEntry> existing, {
    required DateTime when,
    int minutes = 0,
    int pages = 0,
  }) {
    if (minutes <= 0 && pages <= 0) return existing;
    final key = dateKeyOf(when);
    final next = Map<String, DailyReadingEntry>.from(existing);
    final prev = next[key] ?? DailyReadingEntry(dateKey: key);
    next[key] = prev.copyWith(
      minutes: prev.minutes + math.max(0, minutes),
      pages: prev.pages + math.max(0, pages),
    );
    return next;
  }

  static ReadingStatsSummary computeSummary(
    Map<String, DailyReadingEntry> entries, {
    DateTime? now,
    int completedBooksThisYear = 0,
    int yearlyGoalBooks = 0,
  }) {
    final today = now ?? DateTime.now();
    final todayDate = DateTime(today.year, today.month, today.day);
    final todayKey = dateKeyOf(todayDate);
    final todayEntry = entries[todayKey];

    // Last 7 days (oldest -> today)
    final last7 = <DailyReadingEntry>[];
    for (int i = 6; i >= 0; i--) {
      final d = todayDate.subtract(Duration(days: i));
      final k = dateKeyOf(d);
      last7.add(entries[k] ?? DailyReadingEntry(dateKey: k));
    }

    // Active day predicate
    bool isActive(String k) {
      final e = entries[k];
      return e != null && (e.minutes > 0 || e.pages > 0);
    }

    // Current streak (allows continuing today even if not read yet today if yesterday was active)
    int currentStreak = 0;
    DateTime cursor = isActive(todayKey)
        ? todayDate
        : todayDate.subtract(const Duration(days: 1));
    while (isActive(dateKeyOf(cursor))) {
      currentStreak++;
      cursor = cursor.subtract(const Duration(days: 1));
    }

    // Longest streak & totals
    final sortedKeys = entries.keys.where(isActive).toList()..sort();
    int longestStreak = 0;
    int run = 0;
    DateTime? prevDate;
    int totalMinutesAllTime = 0;
    int totalPagesThisYear = 0;
    final yearPrefix = '${todayDate.year}-';

    for (final e in entries.values) {
      totalMinutesAllTime += e.minutes;
      if (e.dateKey.startsWith(yearPrefix)) {
        totalPagesThisYear += e.pages;
      }
    }

    for (final k in sortedKeys) {
      final parsed = DateTime.tryParse(k);
      if (parsed == null) continue;
      if (prevDate != null && parsed.difference(prevDate).inDays == 1) {
        run++;
      } else {
        run = 1;
      }
      if (run > longestStreak) longestStreak = run;
      prevDate = parsed;
    }

    return ReadingStatsSummary(
      todayMinutes: todayEntry?.minutes ?? 0,
      todayPages: todayEntry?.pages ?? 0,
      currentStreakDays: currentStreak,
      longestStreakDays: longestStreak,
      totalMinutesAllTime: totalMinutesAllTime,
      totalPagesThisYear: totalPagesThisYear,
      last7Days: last7,
      completedBooksThisYear: completedBooksThisYear,
      yearlyGoalBooks: yearlyGoalBooks,
    );
  }
}
