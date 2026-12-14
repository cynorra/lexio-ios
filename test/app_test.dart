import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:lexio/account.dart';
import 'package:lexio/app.dart';
import 'package:lexio/data.dart';
import 'package:lexio/logic.dart';
import 'package:lexio/model.dart';
import 'package:lexio/models.dart';
import 'package:lexio/strings.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> _question(String text) => {
      'id': 'q1',
      'correct_index': 1,
      'en': {'question': text, 'options': ['Wrong', 'Right'], 'explanation': 'Because.'},
    };

Map<String, dynamic> _case() => {
      'id': 7,
      'title': 'The Stop',
      'full': 'A car was stopped.',
      'evidence': ['Video'],
      'finalVerdictDefenseWin': 'Acquitted',
      'finalVerdictDefenseLose': 'Convicted',
      'trialSteps': [
        {
          'stepName': 'Opening',
          'defenseChoices': [
            {'text': 'Strong', 'aiResponse': 'Hm', 'scoreEffect': 30},
            {'text': 'Weak', 'aiResponse': 'No', 'scoreEffect': 5},
          ],
          'prosecutionChoices': [
            {'text': 'Charge', 'aiResponse': 'Ok', 'scoreEffect': 20},
          ],
        },
      ],
    };

void main() {
  setUpAll(() => initializeDateFormatting());

  test('daily quiz rewards once a day and keeps the streak', () {
    final monday = DateTime(2026, 12, 14);
    var p = const Progress().completeDaily(3, 5, monday);
    expect(p.score, 60);
    expect(p.streak, 1);
    expect(identical(p.completeDaily(5, 5, monday), p), true);
    p = p.completeDaily(5, 5, DateTime(2026, 12, 15));
    expect(p.streak, 2);
    expect(p.expire(DateTime(2026, 12, 18)).streak, 0);
  });

  test('period keys follow ISO weeks', () {
    expect(periodKey('daily', DateTime(2026, 1, 3)), 'daily_2026-01-03');
    expect(periodKey('weekly', DateTime(2027, 1, 1)), 'weekly_2026-W53');
    expect(periodKey('weekly', DateTime(2026, 12, 14)), 'weekly_2026-W51');
    expect(periodKey('monthly', DateTime(2026, 12, 14)), 'monthly_2026-12');
  });

  test('a trial scores only improvements', () {
    final c = LawCase.parse(_case())!;
    final weak = Trial(c, isDefense: true)..choose(c.steps.first.defense[1]);
    expect(weak.won, false);
    expect(weak.verdict, 'Convicted');
    var p = weak.applyTo(const Progress());
    expect(p.score, 5);
    final strong = Trial(c, isDefense: true)..choose(c.steps.first.defense[0]);
    p = strong.applyTo(p);
    expect(p.score, 30);
    expect(p.caseBest[7], 30);
    expect(strong.metrics, [100, 100, 100, 100]);
    expect(strong.verdict, 'Acquitted');
    expect(strong.applyTo(p).score, 30);
  });

  test('broken content is skipped', () {
    expect(LawCase.parse({'id': 1, 'title': 'x'}), null);
    expect(parseQuestions([
      {'correct_index': 5, 'en': {'question': 'q', 'options': ['a', 'b']}},
      _question('ok'),
    ], 'tr').single.text, 'ok');
  });

  test('every key exists in English and arguments are filled', () {
    expect(t('quiz_question_num', [1, 5], 'en'), 'Question 1 / 5');
    expect(t('reminder_time_auto', [9], 'en'), 'Automatic (09:00)');
    expect(t('share_card_store', const [], 'en'), isNot(contains('Google Play')));
  });

  test('account deletion removes server data', () async {
    final db = FakeFirebaseFirestore();
    final repo = Repository(db: db);
    await repo.addPoints('u1', 'Ada', 10);
    await repo.saveProgress('u1', const Progress(score: 10), 'Ada', null);
    expect((await repo.leaderboard('daily', 'u1', 'x')).single.isMe, true);
    await repo.deleteUserData('u1');
    expect((await db.collection('users').doc('u1').get()).exists, false);
    expect(await repo.leaderboard('weekly', 'u1', 'x'), isEmpty);
  });

  testWidgets('a guest can play without signing in', (tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final db = FakeFirebaseFirestore();
    await db.collection('dailyQuizzes').doc('US').collection('days').doc(dayKey(DateTime.now())).set({
      'questions': [_question('Is this law?')],
    });
    final model = AppModel(await SharedPreferences.getInstance(), Repository(db: db),
        Account(auth: MockFirebaseAuth()));
    await tester.pumpWidget(LexioApp(model));
    await tester.tap(find.text('Continue without an account'));
    await tester.pumpAndSettle();
    await tester.tap(find.text("Today's Law Quiz"));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Right'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Finish Quiz ✓'));
    await tester.pumpAndSettle();
    expect(model.progress.score, 100);
    expect(find.text('1 / 1 correct'), findsOneWidget);
    expect((await db.collection('leaderboards').get()).docs, isEmpty);
  });
}
