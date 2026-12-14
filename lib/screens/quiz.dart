import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../ads.dart';
import '../app.dart';
import '../logic.dart';
import '../model.dart';
import '../models.dart';
import '../reminders.dart';
import '../share.dart';
import '../strings.dart';
import '../theme.dart';

enum QuizMode { daily, practice, exam }

/// An answer button that turns green or red once the question is answered.
class OptionTile extends StatelessWidget {
  const OptionTile(this.text, {super.key, required this.correct, required this.selected, required this.answered, this.onTap});
  final String text;
  final bool correct, selected, answered;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final color = !answered ? null : correct ? p.green : selected ? p.red : null;
    return Opacity(
      opacity: answered && color == null ? 0.55 : 1,
      child: Panel(
        border: color,
        padding: const EdgeInsets.all(15),
        onTap: answered ? null : onTap,
        child: Row(children: [
          Expanded(child: Text(text)),
          if (color != null) Icon(correct ? Icons.check_circle : Icons.cancel, color: color, size: 20),
        ]),
      ),
    );
  }
}

class QuizScreen extends StatefulWidget {
  const QuizScreen(this.mode, {super.key});
  final QuizMode mode;

  @override
  State<QuizScreen> createState() => _QuizScreenState();
}

class _QuizScreenState extends State<QuizScreen> {
  Future<({String date, List<Question> questions})?>? _quiz;
  final _answers = <bool>[];
  int _index = 0;
  int? _selected;

  Future<({String date, List<Question> questions})?> _load(AppModel m) async {
    final today = dayKey(DateTime.now());
    switch (widget.mode) {
      case QuizMode.daily:
        return m.repo.dailyQuiz(m.country, today, m.language);
      case QuizMode.exam:
        return m.repo.examQuiz(m.exam, today, m.language);
      case QuizMode.practice:
        final questions = await m.repo.practice(m.country, m.language);
        return questions.isEmpty ? null : (date: today, questions: questions);
    }
  }

  @override
  Widget build(BuildContext context) {
    final m = Scope.of(context);
    _quiz ??= _load(m);
    final title = t(switch (widget.mode) {
      QuizMode.daily => 'daily_quiz_screen_title',
      QuizMode.practice => 'practice_title',
      QuizMode.exam => 'exam_quiz_title',
    });
    final exam = widget.mode == QuizMode.exam;
    return Scaffold(
      appBar: AppBar(title: Text(title, style: serif(20))),
      bottomNavigationBar: const BannerSlot(),
      body: FutureBuilder(
        future: _quiz,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final data = snapshot.data;
          if (data == null) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(30),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(t(exam ? 'exam_load_failed' : 'quiz_load_failed'), textAlign: TextAlign.center),
                  IconButton(
                      onPressed: () => setState(() => _quiz = null), icon: const Icon(Icons.refresh, color: accent)),
                ]),
              ),
            );
          }
          return _question(m, data.questions, data.date);
        },
      ),
    );
  }

  Widget _question(AppModel m, List<Question> questions, String date) {
    final q = questions[_index];
    final answered = _selected != null;
    final last = _index == questions.length - 1;
    return ListView(padding: const EdgeInsets.all(20), children: [
      LinearProgressIndicator(value: (_index + 1) / questions.length, minHeight: 5, borderRadius: BorderRadius.circular(4)),
      const SizedBox(height: 10),
      Row(children: [
        Expanded(
            child: Text(t('quiz_question_num', [_index + 1, questions.length]),
                style: TextStyle(color: context.palette.muted))),
        Text('🔥 ${t('quiz_streak_badge', [m.progress.streak])}'),
      ]),
      if (widget.mode != QuizMode.practice && date != dayKey(DateTime.now()))
        Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(t('quiz_stale_note', [date]), style: const TextStyle(color: accent, fontSize: 12))),
      const SizedBox(height: 16),
      Text(q.text, style: serif(22)),
      const SizedBox(height: 16),
      for (var i = 0; i < q.options.length; i++)
        OptionTile('${String.fromCharCode(65 + i)}.  ${q.options[i]}',
            correct: i == q.correct,
            selected: i == _selected,
            answered: answered,
            onTap: () {
              HapticFeedback.lightImpact();
              setState(() {
                _selected = i;
                _answers.add(i == q.correct);
              });
            }),
      if (answered) ...[
        Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(t('quiz_explanation_header'), style: serif(17)),
            const SizedBox(height: 8),
            Text('${t(_selected == q.correct ? 'quiz_correct_prefix' : 'quiz_incorrect_prefix')}${q.explanation}'),
          ]),
        ),
        FilledButton(
          onPressed: () {
            if (last) {
              _finish(m);
            } else {
              setState(() {
                _index++;
                _selected = null;
              });
            }
          },
          child: Text(t(last ? 'btn_finish_quiz' : 'btn_next_question')),
        ),
      ],
    ]);
  }

  Future<void> _finish(AppModel m) async {
    final answers = List<bool>.of(_answers);
    final correct = answers.where((a) => a).length;
    var earned = 0, streak = 0;
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    if (widget.mode == QuizMode.daily) {
      final next = m.progress.completeDaily(correct, answers.length, DateTime.now());
      if (identical(next, m.progress)) {
        messenger.showSnackBar(SnackBar(content: Text(t('quiz_already_done_toast'))));
        navigator.pop();
        return;
      }
      earned = next.score - m.progress.score;
      streak = next.streak;
      m.update(next);
      Reminders.recordQuiz(m.prefs);
    } else if (widget.mode == QuizMode.exam) {
      m.prefs.setString('exam_result_${m.exam}', '${dayKey(DateTime.now())}|$correct|${answers.length}');
    }
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheet) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(
                t(switch (widget.mode) {
                  QuizMode.daily => 'result_title_daily',
                  QuizMode.practice => 'result_title_practice',
                  QuizMode.exam => 'result_title_exam',
                }),
                style: serif(24)),
            const SizedBox(height: 10),
            Text(t('result_score', [correct, answers.length]), style: const TextStyle(fontSize: 18)),
            const SizedBox(height: 8),
            Text(emojiPattern(answers), style: const TextStyle(fontSize: 22)),
            if (earned > 0) Text(t('result_points', [earned]), style: const TextStyle(color: accent)),
            if (streak > 0) Text('🔥 ${t('result_streak', [streak])}'),
            const SizedBox(height: 12),
            Text(t('result_cta'), textAlign: TextAlign.center, style: TextStyle(color: sheet.palette.text2)),
            const SizedBox(height: 14),
            FilledButton(onPressed: () => shareResult(sheet, answers, streak), child: Text(t('btn_share_result'))),
            const SizedBox(height: 8),
            OutlinedButton(onPressed: () => invite(sheet), child: Text(t('btn_invite_friends'))),
            TextButton(onPressed: () => Navigator.pop(sheet), child: Text(t('btn_close'))),
          ]),
        ),
      ),
    );
    if (mounted) navigator.pop();
  }
}
