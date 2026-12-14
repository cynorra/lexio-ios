import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../ads.dart';
import '../app.dart';
import '../logic.dart';
import '../models.dart';
import '../shots.dart';
import '../strings.dart';
import '../theme.dart';
import 'exam.dart';
import 'quiz.dart';
import 'simulation.dart';

/// Home tab: today's quiz, exam prep and the trial simulations.
class CasesScreen extends StatelessWidget {
  const CasesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final m = Scope.of(context);
    final country = m.country;
    return ListView(padding: const EdgeInsets.all(20), children: [
      PageTitle(t('case_list_eyebrow'), t('case_list_heading'), subtitle: t('case_list_subheading')),
      const DailyCard(),
      Panel(
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ExamScreen())),
        child: Row(children: [
          const Icon(Icons.school_outlined, color: accent, size: 30),
          const SizedBox(width: 14),
          Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(t('exam_banner_title'), style: serif(19)),
            const SizedBox(height: 4),
            Text(t('exam_banner_subtitle'), style: TextStyle(color: context.palette.text2, fontSize: 13)),
          ])),
          const Icon(Icons.chevron_right),
        ]),
      ),
      const SizedBox(height: 8),
      Loader<List<LawCase>>(
        load: () => m.repo.cases(country),
        failed: t('cases_load_failed'),
        empty: t('case_list_empty'),
        builder: (context, cases) => Column(children: [
          if (shot == 'case') _OpenFirst(cases.first),
          for (final c in cases)
            Panel(
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => CaseScreen(c))),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(
                      child: Text(c.tagLabel.toUpperCase(),
                          style: const TextStyle(color: accent, fontSize: 11, fontWeight: FontWeight.w700))),
                  if (m.progress.caseBest.containsKey(c.id))
                    Icon(Icons.check_circle, size: 18, color: context.palette.green),
                ]),
                const SizedBox(height: 8),
                Text(c.title, style: serif(20)),
                const SizedBox(height: 6),
                Text(c.preview, style: TextStyle(color: context.palette.text2)),
                const SizedBox(height: 10),
                Text([c.ref, c.duration, c.difficulty].where((s) => s.isNotEmpty).join('  ·  '),
                    style: TextStyle(color: context.palette.muted, fontSize: 12)),
              ]),
            ),
        ]),
      ),
    ]);
  }
}

/// Today's quiz; practice once it has been played.
class DailyCard extends StatefulWidget {
  const DailyCard({super.key});
  @override
  State<DailyCard> createState() => _DailyCardState();
}

class _DailyCardState extends State<DailyCard> {
  Future<bool>? _published;

  @override
  Widget build(BuildContext context) {
    final m = Scope.of(context);
    final now = DateTime.now();
    final done = m.progress.lastQuizDate == dayKey(now);
    _published ??= m.repo.quizExists(m.country, dayKey(now)).catchError((_) => true);
    return FutureBuilder<bool>(
      future: _published,
      builder: (context, snapshot) {
        final notReady = !done && snapshot.data == false;
        final left = DateTime(now.year, now.month, now.day + 1).difference(now);
        final sub = done
            ? t('hero_sub_done', [t('hero_countdown', [left.inHours, left.inMinutes % 60])])
            : t(notReady ? 'hero_sub_soon' : 'hero_sub_new');
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Material(
            borderRadius: BorderRadius.circular(18),
            clipBehavior: Clip.antiAlias,
            color: heroEdge,
            child: Ink(
              decoration: const BoxDecoration(gradient: LinearGradient(colors: [heroTop, heroEdge])),
              child: InkWell(
                onTap: () => Navigator.push(context,
                    MaterialPageRoute(builder: (_) => QuizScreen(done ? QuizMode.practice : QuizMode.daily))),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Expanded(
                          child: Text(t(done ? 'hero_daily_done' : notReady ? 'hero_daily_soon' : 'hero_daily_new'),
                              style: const TextStyle(color: Color(0xFFFDBA74), fontWeight: FontWeight.w700))),
                      Text(DateFormat.yMMMd(m.language).format(now),
                          style: const TextStyle(color: Color(0xFF9DB0D0), fontSize: 12)),
                    ]),
                    const SizedBox(height: 10),
                    Text(t('daily_quiz_banner_title'), style: serif(24, color: Colors.white)),
                    const SizedBox(height: 6),
                    Text(sub, style: const TextStyle(color: Color(0xFFCBD5E1))),
                    const SizedBox(height: 14),
                    Row(children: [
                      Expanded(
                          child: Text('🔥 ${t('hero_streak', [m.progress.streak])}',
                              style: const TextStyle(color: Colors.white))),
                      Text('${t(done ? 'hero_cta_practice' : notReady ? 'hero_cta_last' : 'hero_cta_start')}  →',
                          style: const TextStyle(color: accent, fontWeight: FontWeight.w700)),
                    ]),
                  ]),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class CaseScreen extends StatelessWidget {
  const CaseScreen(this.lawCase, {super.key});
  final LawCase lawCase;

  Widget _role(BuildContext context, bool defense) => Panel(
        border: defense ? context.palette.green : context.palette.red,
        onTap: () => Navigator.pushReplacement(
            context, MaterialPageRoute(builder: (_) => SimulationScreen(lawCase, isDefense: defense))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(t(defense ? 'case_detail_defense_title' : 'case_detail_prosecution_title'),
              style: serif(19, color: defense ? context.palette.green : context.palette.red)),
          const SizedBox(height: 6),
          Text(t(defense ? 'case_detail_defense_desc' : 'case_detail_prosecution_desc'),
              style: TextStyle(color: context.palette.text2)),
        ]),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(),
        bottomNavigationBar: const BannerSlot(),
        body: ListView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 30), children: [
          PageTitle(lawCase.tagLabel, lawCase.title, subtitle: '${t('case_detail_ref_prefix')}${lawCase.ref}'),
          Text(t('case_detail_summary_header'), style: serif(20)),
          const SizedBox(height: 8),
          Text(lawCase.full, style: const TextStyle(height: 1.5)),
          const SizedBox(height: 20),
          Text(t('case_evidence_header'), style: serif(20)),
          for (final e in lawCase.evidence)
            Padding(padding: const EdgeInsets.only(top: 8), child: Text('•  $e')),
          const SizedBox(height: 24),
          Text(t('case_detail_role_header'), style: serif(20)),
          const SizedBox(height: 4),
          Text(t('case_detail_role_prompt'), style: TextStyle(color: context.palette.text2)),
          const SizedBox(height: 12),
          _role(context, true),
          _role(context, false),
        ]),
      );
}

/// Screenshot mode only: opens a case as soon as the list has loaded.
class _OpenFirst extends StatefulWidget {
  const _OpenFirst(this.lawCase);
  final LawCase lawCase;

  @override
  State<_OpenFirst> createState() => _OpenFirstState();
}

class _OpenFirstState extends State<_OpenFirst> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) =>
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => CaseScreen(widget.lawCase))));
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
