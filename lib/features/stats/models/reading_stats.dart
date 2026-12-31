class DailyReadingEntry {
  const DailyReadingEntry({
    required this.dateKey, // YYYY-MM-DD
    this.minutes = 0,
    this.pages = 0,
  });

  final String dateKey;
  final int minutes;
  final int pages;

  DailyReadingEntry copyWith({int? minutes, int? pages}) {
    return DailyReadingEntry(
      dateKey: dateKey,
      minutes: minutes ?? this.minutes,
      pages: pages ?? this.pages,
    );
  }

  Map<String, dynamic> toJson() => {'m': minutes, 'p': pages};

  static DailyReadingEntry fromJson(String dateKey, Map<String, dynamic> json) {
    return DailyReadingEntry(
      dateKey: dateKey,
      minutes: (json['m'] as num?)?.toInt() ?? 0,
      pages: (json['p'] as num?)?.toInt() ?? 0,
    );
  }
}

class ReadingStatsSummary {
  const ReadingStatsSummary({
    required this.todayMinutes,
    required this.todayPages,
    required this.currentStreakDays,
    required this.longestStreakDays,
    required this.totalMinutesAllTime,
    required this.totalPagesThisYear,
    required this.last7Days,
    required this.completedBooksThisYear,
    this.yearlyGoalBooks = 0,
  });

  final int todayMinutes;
  final int todayPages;
  final int currentStreakDays;
  final int longestStreakDays;
  final int totalMinutesAllTime;
  final int totalPagesThisYear;
  final List<DailyReadingEntry> last7Days;
  final int completedBooksThisYear;

  /// `0` means no yearly goal enabled.
  final int yearlyGoalBooks;

  double get yearlyGoalProgress => yearlyGoalBooks <= 0
      ? 0.0
      : (completedBooksThisYear / yearlyGoalBooks).clamp(0.0, 1.0);
}
