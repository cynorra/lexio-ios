import 'package:flutter/material.dart';
import '../ads.dart';
import '../app.dart';
import '../logic.dart';
import '../models.dart';
import '../strings.dart';
import '../theme.dart';
import 'quiz.dart';

class ExamScreen extends StatefulWidget {
  const ExamScreen({super.key});
  @override
  State<ExamScreen> createState() => _ExamScreenState();
}

class _ExamScreenState extends State<ExamScreen> {
  @override
  Widget build(BuildContext context) {
    final m = Scope.of(context);
    final exam = findExam(m.exam)!;
    final saved = (m.prefs.getString('exam_result_${exam.id}') ?? '').split('|');
    final today = saved.length == 3 && saved[0] == dayKey(DateTime.now());
    return Scaffold(
      appBar: AppBar(title: Text(t('exam_screen_title'), style: serif(20))),
      bottomNavigationBar: const BannerSlot(),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        PageTitle(t('exam_eyebrow'), t('exam_heading'), subtitle: t('exam_subheading')),
        Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(t('exam_selected_label'), style: TextStyle(color: context.palette.muted, fontSize: 12)),
            const SizedBox(height: 6),
            Text(exam.label, style: serif(20)),
            if (today)
              Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(t('exam_result_today', [saved[1], saved[2]]),
                      style: TextStyle(color: context.palette.green))),
          ]),
        ),
        FilledButton(
            onPressed: () async {
              await Navigator.push(context, MaterialPageRoute(builder: (_) => const QuizScreen(QuizMode.exam)));
              if (mounted) setState(() {});
            },
            child: Text(t('exam_start_btn'))),
        const SizedBox(height: 10),
        OutlinedButton(
            onPressed: () async {
              final picked = await showDialog<String>(
                context: context,
                builder: (dialog) => SimpleDialog(title: Text(t('exam_dialog_title')), children: [
                  for (final e in exams)
                    SimpleDialogOption(onPressed: () => Navigator.pop(dialog, e.id), child: Text(e.label)),
                ]),
              );
              if (picked != null) await m.setExam(picked);
            },
            child: Text(t('exam_change_btn'))),
        const SizedBox(height: 20),
        Text(t('exam_how_it_works'), style: TextStyle(color: context.palette.text2)),
        const SizedBox(height: 12),
        Text(t('exam_disclaimer'), style: TextStyle(color: context.palette.muted, fontSize: 12)),
      ]),
    );
  }
}
