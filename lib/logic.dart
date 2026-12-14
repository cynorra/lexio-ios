/// Scoring rules, ported from the Android app. No plugins here so tests can cover all of it.
library;

import 'dart:math';
import 'models.dart';

const quizMaxPoints = 100;
const _winRatio = 0.6;

String _two(int n) => n.toString().padLeft(2, '0');

String dayKey(DateTime d) => '${d.year}-${_two(d.month)}-${_two(d.day)}';

String previousDay(DateTime d) => dayKey(DateTime(d.year, d.month, d.day - 1));

/// Leaderboard document id for "daily", "weekly" (ISO week) or "monthly".
String periodKey(String interval, DateTime d) {
  if (interval == 'monthly') return 'monthly_${d.year}-${_two(d.month)}';
  if (interval == 'weekly') {
    final day = DateTime.utc(d.year, d.month, d.day);
    final thursday = day.add(Duration(days: DateTime.thursday - day.weekday));
    final week = thursday.difference(DateTime.utc(thursday.year, 1, 1)).inDays ~/ 7 + 1;
    return 'weekly_${thursday.year}-W${_two(week)}';
  }
  return 'daily_${dayKey(d)}';
}

class Progress {
  const Progress({this.score = 0, this.streak = 0, this.lastQuizDate, this.instagram, this.caseBest = const {}});
  final int score, streak;
  final String? lastQuizDate, instagram;
  final Map<int, int> caseBest;

  int get casesSolved => caseBest.length;

  Progress copyWith({int? score, int? streak, String? lastQuizDate, Map<int, int>? caseBest}) => Progress(
      score: score ?? this.score,
      streak: streak ?? this.streak,
      lastQuizDate: lastQuizDate ?? this.lastQuizDate,
      instagram: instagram,
      caseBest: caseBest ?? this.caseBest);

  Progress withInstagram(String? handle) => Progress(
      score: score, streak: streak, lastQuizDate: lastQuizDate, instagram: handle, caseBest: caseBest);

  /// Keeps the best of both copies (device and server).
  Progress merge(Progress other) {
    final best = {...caseBest};
    other.caseBest.forEach((id, value) => best[id] = max(value, best[id] ?? value));
    final newer = other.lastQuizDate != null &&
        (lastQuizDate == null || other.lastQuizDate!.compareTo(lastQuizDate!) > 0);
    final quiz = newer ? other : this;
    return Progress(
        score: max(score, other.score),
        streak: quiz.streak,
        lastQuizDate: quiz.lastQuizDate,
        instagram: instagram ?? other.instagram,
        caseBest: best);
  }

  /// A streak only survives if the last daily quiz was today or yesterday.
  Progress expire(DateTime now) =>
      lastQuizDate == dayKey(now) || lastQuizDate == previousDay(now) ? this : copyWith(streak: 0);

  /// Rewards today's daily quiz once.
  Progress completeDaily(int correct, int total, DateTime now) {
    final today = dayKey(now);
    if (total <= 0 || lastQuizDate == today) return this;
    return copyWith(
        streak: lastQuizDate == previousDay(now) ? streak + 1 : 1,
        lastQuizDate: today,
        score: score + (quizMaxPoints * correct / total).round());
  }

  Map<String, dynamic> toMap() => {
        'score': score,
        'dailyStreak': streak,
        'lastQuizDate': lastQuizDate,
        'instagramHandle': instagram,
        'caseBest': {for (final e in caseBest.entries) '${e.key}': e.value},
      };

  static Progress fromMap(Map<String, dynamic> m) {
    final best = <int, int>{};
    final raw = m['caseBest'];
    if (raw is Map) {
      raw.forEach((k, v) {
        final id = int.tryParse('$k');
        if (id != null && v is num) best[id] = v.toInt();
      });
    }
    final score = m['score'], streak = m['dailyStreak'];
    final last = m['lastQuizDate'], insta = m['instagramHandle'];
    return Progress(
        score: score is num ? score.toInt() : 0,
        streak: streak is num ? streak.toInt() : 0,
        lastQuizDate: last is String ? last : null,
        instagram: insta is String ? insta : null,
        caseBest: best);
  }
}

/// One run through a case as defense or prosecution.
class Trial {
  Trial(this.lawCase, {required this.isDefense});
  final LawCase lawCase;
  final bool isDefense;
  final List<Choice> picked = [];

  bool get finished => picked.length >= lawCase.steps.length;
  TrialStep get step => lawCase.steps[picked.length];
  int get score => picked.fold(0, (sum, c) => sum + c.score);

  static int _bestOf(List<Choice> choices) => choices.fold(0, (m, c) => max(m, c.score));

  int get maxScore => max(1, lawCase.steps.fold(0, (sum, s) => sum + _bestOf(s.choices(isDefense))));

  bool get won => score >= _winRatio * maxScore;

  String get verdict => (isDefense == won) ? lawCase.defenseWin : lawCase.defenseLose;

  void choose(Choice c) {
    if (!finished) picked.add(c);
  }

  /// Argument, evidence, analysis and statutory percentages shown with the verdict.
  List<int> get metrics {
    final steps = <int>[
      for (var i = 0; i < picked.length; i++)
        (picked[i].score * 100 / max(1, _bestOf(lawCase.steps[i].choices(isDefense)))).round().clamp(0, 100),
    ];
    final overall = steps.isEmpty ? 0 : steps.reduce((a, b) => a + b) ~/ steps.length;
    return [for (var i = 0; i < 3; i++) i < steps.length ? steps[i] : overall, overall];
  }

  /// Career points only grow when the case's best score improves.
  Progress applyTo(Progress p) {
    if (!finished) return p;
    final before = p.caseBest[lawCase.id] ?? 0;
    return p.copyWith(
        score: p.score + max(0, score - before),
        caseBest: {...p.caseBest, lawCase.id: max(before, score)});
  }
}

String rankKey(int score) {
  if (score >= 1000) return 'rank_supreme_justice';
  if (score >= 500) return 'rank_senior_judge';
  if (score >= 200) return 'rank_specialist_attorney';
  if (score >= 50) return 'rank_legal_intern';
  return 'rank_law_student';
}
