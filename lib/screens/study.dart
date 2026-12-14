import 'package:flutter/material.dart';
import 'package:flutter_widget_from_html_core/flutter_widget_from_html_core.dart';
import '../ads.dart';
import '../app.dart';
import '../models.dart';
import '../strings.dart';
import '../theme.dart';
import 'quiz.dart';

class StudyScreen extends StatelessWidget {
  const StudyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final m = Scope.of(context);
    return ListView(padding: const EdgeInsets.all(20), children: [
      PageTitle(t('study_portal_eyebrow'), t('study_portal_heading'), subtitle: t('study_portal_subheading')),
      Loader<List<StudyTopic>>(
        load: () => m.repo.studySets(m.country, m.language),
        failed: t('study_load_failed'),
        empty: t('study_empty'),
        builder: (context, topics) => Column(children: [
          for (final topic in topics)
            Panel(
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => TopicScreen(topic))),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(topic.category.toUpperCase(),
                    style: const TextStyle(color: accent, fontSize: 11, fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                Text(topic.title, style: serif(20)),
                const SizedBox(height: 6),
                Text(topic.summary, style: TextStyle(color: context.palette.text2)),
                const SizedBox(height: 8),
                Text(t('study_card_read_time', [topic.minutes]),
                    style: TextStyle(color: context.palette.muted, fontSize: 12)),
              ]),
            ),
        ]),
      ),
    ]);
  }
}

class TopicScreen extends StatefulWidget {
  const TopicScreen(this.topic, {super.key});
  final StudyTopic topic;

  @override
  State<TopicScreen> createState() => _TopicScreenState();
}

class _TopicScreenState extends State<TopicScreen> {
  final _selected = <int, int>{};

  @override
  Widget build(BuildContext context) {
    final topic = widget.topic;
    return Scaffold(
      appBar: AppBar(),
      bottomNavigationBar: const BannerSlot(),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 30), children: [
        PageTitle(topic.category, topic.title,
            subtitle: topic.reference.isEmpty ? null : t('study_reference', [topic.reference])),
        HtmlWidget(topic.lesson, textStyle: const TextStyle(height: 1.5)),
        if (topic.questions.isNotEmpty) ...[
          const SizedBox(height: 20),
          Text(t('study_quiz_header'), style: serif(22)),
          for (final (i, q) in topic.questions.indexed) ...[
            Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text('${i + 1}. ${q.text}', style: const TextStyle(fontWeight: FontWeight.w700))),
            for (var o = 0; o < q.options.length; o++)
              OptionTile(q.options[o],
                  correct: o == q.correct,
                  selected: _selected[i] == o,
                  answered: _selected.containsKey(i),
                  onTap: () => setState(() => _selected[i] = o)),
            if (_selected.containsKey(i))
              Text('${t(_selected[i] == q.correct ? 'quiz_correct_prefix' : 'quiz_incorrect_prefix')}${q.explanation}',
                  style: TextStyle(color: context.palette.text2)),
          ],
        ],
      ]),
    );
  }
}
