/// Content shapes written by the quiz generator (see the Android repo, tools/quizgen).
class Question {
  const Question(this.text, this.options, this.correct, this.explanation);
  final String text;
  final List<String> options;
  final int correct;
  final String explanation;
}

String _str(Object? o) => o is String ? o : '';

/// Picks [lang] from an {"en": ..., "tr": ...} map, falling back to English.
String localized(Object? value, String lang) {
  if (value is! Map) return '';
  final picked = _str(value[lang]);
  return picked.isNotEmpty ? picked : _str(value['en']);
}

/// Malformed questions are skipped rather than failing the whole quiz.
List<Question> parseQuestions(Object? raw, String lang) {
  final result = <Question>[];
  if (raw is! List) return result;
  for (final q in raw) {
    if (q is! Map) continue;
    final l = q[lang] is Map ? q[lang] : q['en'];
    final correct = q['correct_index'];
    if (l is! Map || correct is! num || l['options'] is! List) continue;
    final options = (l['options'] as List).whereType<String>().toList();
    final text = l['question'];
    if (text is! String || options.length < 2 || correct < 0 || correct >= options.length) continue;
    result.add(Question(text, options, correct.toInt(), _str(l['explanation'])));
  }
  return result;
}

class StudyTopic {
  const StudyTopic(this.title, this.category, this.summary, this.lesson, this.minutes, this.reference,
      this.questions);
  final String title, category, summary, lesson, reference;
  final int minutes;
  final List<Question> questions;

  static StudyTopic? parse(Map<String, dynamic> d, String lang) {
    final title = localized(d['title'], lang);
    final lesson = localized(d['lesson'], lang);
    if (title.isEmpty || lesson.isEmpty) return null;
    final minutes = d['minutes'];
    return StudyTopic(title, localized(d['category'], lang), localized(d['summary'], lang), lesson,
        minutes is num ? minutes.toInt() : 5, _str(d['reference']), parseQuestions(d['questions'], lang));
  }
}

class Choice {
  const Choice(this.text, this.response, this.score);
  final String text, response;
  final int score;
}

class TrialStep {
  const TrialStep(this.name, this.defense, this.prosecution);
  final String name;
  final List<Choice> defense, prosecution;
  List<Choice> choices(bool isDefense) => isDefense ? defense : prosecution;
}

/// A trial simulation. Generated cases are English only, whatever the jurisdiction.
class LawCase {
  const LawCase({
    required this.id,
    required this.tagLabel,
    required this.title,
    required this.preview,
    required this.difficulty,
    required this.duration,
    required this.ref,
    required this.full,
    required this.evidence,
    required this.steps,
    required this.defenseWin,
    required this.defenseLose,
  });
  final int id;
  final String tagLabel, title, preview, difficulty, duration, ref, full, defenseWin, defenseLose;
  final List<String> evidence;
  final List<TrialStep> steps;

  static List<Choice> _choices(Object? raw) => [
        if (raw is List)
          for (final c in raw)
            if (c is Map && _str(c['text']).isNotEmpty && c['scoreEffect'] is num)
              Choice(_str(c['text']), _str(c['aiResponse']), (c['scoreEffect'] as num).toInt()),
      ];

  /// A malformed case is skipped (null).
  static LawCase? parse(Map<String, dynamic> d) {
    final id = d['id'];
    final title = _str(d['title']);
    final full = _str(d['full']);
    final raw = d['trialSteps'];
    if (id is! num || title.isEmpty || full.isEmpty || raw is! List) return null;
    final steps = <TrialStep>[];
    for (final s in raw) {
      if (s is! Map) return null;
      final defense = _choices(s['defenseChoices']);
      final prosecution = _choices(s['prosecutionChoices']);
      if (defense.isEmpty || prosecution.isEmpty) return null;
      steps.add(TrialStep(_str(s['stepName']), defense, prosecution));
    }
    if (steps.isEmpty) return null;
    return LawCase(
      id: id.toInt(),
      tagLabel: _str(d['tagLabel']),
      title: title,
      preview: _str(d['preview']),
      difficulty: _str(d['difficulty']),
      duration: _str(d['duration']),
      ref: _str(d['ref']),
      full: full,
      evidence: [if (d['evidence'] is List) ...(d['evidence'] as List).whereType<String>()],
      steps: steps,
      defenseWin: _str(d['finalVerdictDefenseWin']),
      defenseLose: _str(d['finalVerdictDefenseLose']),
    );
  }
}

class LeaderEntry {
  const LeaderEntry(this.rank, this.name, this.score, this.isMe);
  final int rank, score;
  final String name;
  final bool isMe;
}

const jurisdictions = ['US', 'UK', 'DE', 'FR', 'ES', 'IT', 'TR'];

class Exam {
  const Exam(this.id, this.country, this.name);
  final String id, country, name;
  String get label => '${flag(country)} $name';
}

const exams = [
  Exam('us-ube', 'US', 'UBE – Uniform Bar Exam'),
  Exam('us-mbe', 'US', 'MBE – Multistate Bar Exam'),
  Exam('us-mpre', 'US', 'MPRE – Professional Responsibility'),
  Exam('us-calbar', 'US', 'California Bar Exam'),
  Exam('uk-sqe1', 'UK', 'SQE1 – Solicitors Qualifying Exam'),
  Exam('de-staatsexamen', 'DE', 'Erstes Juristisches Staatsexamen'),
  Exam('fr-crfpa', 'FR', "Examen d'entrée au CRFPA"),
  Exam('es-acceso-abogacia', 'ES', 'Prueba de acceso a la abogacía'),
  Exam('it-esame-avvocato', 'IT', 'Esame di abilitazione forense'),
  Exam('tr-hmgs', 'TR', 'HMGS – Hukuk Mesleklerine Giriş Sınavı'),
  Exam('tr-hakim-savci', 'TR', 'Hâkim ve Savcı Adaylığı Sınavı'),
];

Exam? findExam(String id) {
  for (final e in exams) {
    if (e.id == id) return e;
  }
  return null;
}

String defaultExam(String country) =>
    exams.firstWhere((e) => e.country == country, orElse: () => exams.first).id;

String flag(String country) => const {
      'US': '🇺🇸',
      'UK': '🇬🇧',
      'DE': '🇩🇪',
      'FR': '🇫🇷',
      'ES': '🇪🇸',
      'IT': '🇮🇹',
      'TR': '🇹🇷',
    }[country] ??
    '';
