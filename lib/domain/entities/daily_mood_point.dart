class DailyMoodPoint {
  final DateTime date;
  final String? moodImagePath;
  final int? summaryScore;
  final int recordCount;
  const DailyMoodPoint(this.date,
      {this.moodImagePath, this.summaryScore, this.recordCount = 0});

  // Display-only estimates. Never write these to the user's summary.
  int? get value =>
      summaryScore ??
      const {
        'happy.png': 9,
        'loved.png': 8,
        'calm.png': 6,
        'confused.png': 5,
        'tired.png': 4,
        'annoyed.png': 3,
        'anxious.png': 3,
        'sad.png': 2
      }[moodImagePath?.split('/').last];
}
