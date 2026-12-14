import 'package:cloud_firestore/cloud_firestore.dart';
import 'logic.dart';
import 'models.dart';

/// A quiz and the day it was published (may be older than today).
typedef Quiz = ({String date, List<Question> questions});

/// The same Firestore project and paths as the Android app.
class Repository {
  Repository({FirebaseFirestore? db}) : _db = db ?? FirebaseFirestore.instance;
  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> _days(String country) =>
      _db.collection('dailyQuizzes').doc(country).collection('days');

  /// Today's quiz, or the most recent published one. Null when there is none.
  Future<Quiz?> _quiz(CollectionReference<Map<String, dynamic>> days, String date, String lang) async {
    final doc = await days.doc(date).get();
    var questions = parseQuestions(doc.data()?['questions'], lang);
    if (questions.isNotEmpty) return (date: date, questions: questions);
    final latest = await days.orderBy(FieldPath.documentId, descending: true).limit(1).get();
    for (final d in latest.docs) {
      questions = parseQuestions(d.data()['questions'], lang);
      if (questions.isNotEmpty) return (date: d.id, questions: questions);
    }
    return null;
  }

  Future<Quiz?> dailyQuiz(String country, String date, String lang) => _quiz(_days(country), date, lang);

  Future<Quiz?> examQuiz(String examId, String date, String lang) =>
      _quiz(_db.collection('examQuizzes').doc(examId).collection('days'), date, lang);

  Future<bool> quizExists(String country, String date) async => (await _days(country).doc(date).get()).exists;

  /// Ten questions mixed from the last three weeks. Nothing is rewarded.
  Future<List<Question>> practice(String country, String lang) async {
    final snapshot = await _days(country).orderBy(FieldPath.documentId, descending: true).limit(21).get();
    final pool = [for (final d in snapshot.docs) ...parseQuestions(d.data()['questions'], lang)]..shuffle();
    final seen = <String>{};
    final picked = <Question>[];
    for (final q in pool) {
      // Older days can repeat a near-identical question.
      var key = q.text.toLowerCase().replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), ' ').trim();
      if (key.length > 60) key = key.substring(0, 60);
      if (seen.add(key)) picked.add(q);
      if (picked.length == 10) break;
    }
    return picked;
  }

  Future<List<LawCase>> cases(String country) async {
    final snapshot = await _db
        .collection('caseLibrary')
        .doc(country)
        .collection('cases')
        .orderBy('publishedAt', descending: true)
        .limit(60)
        .get();
    return [for (final d in snapshot.docs) ?LawCase.parse(d.data())];
  }

  Future<List<StudyTopic>> studySets(String country, String lang) async {
    final snapshot = await _db
        .collection('studySets')
        .doc(country)
        .collection('sets')
        .orderBy('publishedAt', descending: true)
        .limit(30)
        .get();
    return [for (final d in snapshot.docs) ?StudyTopic.parse(d.data(), lang)];
  }

  Future<List<LeaderEntry>> leaderboard(String interval, String uid, String defaultName) async {
    final snapshot = await _db
        .collection('leaderboards')
        .doc(periodKey(interval, DateTime.now()))
        .collection('entries')
        .orderBy('score', descending: true)
        .limit(20)
        .get();
    final list = <LeaderEntry>[];
    for (final d in snapshot.docs) {
      final score = d.data()['score'];
      if (score is! num || score <= 0) continue;
      final name = d.data()['name'];
      list.add(LeaderEntry(list.length + 1, name is String && name.isNotEmpty ? name : defaultName,
          score.toInt(), d.id == uid));
    }
    return list;
  }

  Future<void> addPoints(String uid, String name, int points) async {
    if (points <= 0) return;
    final now = DateTime.now();
    final keys = [for (final i in ['daily', 'weekly', 'monthly']) periodKey(i, now)];
    final batch = _db.batch();
    for (final key in keys) {
      batch.set(
          _db.collection('leaderboards').doc(key).collection('entries').doc(uid),
          {'name': name, 'score': FieldValue.increment(points), 'updatedAt': now.millisecondsSinceEpoch},
          SetOptions(merge: true));
    }
    batch.set(_db.collection('users').doc(uid), {'boards': FieldValue.arrayUnion(keys)}, SetOptions(merge: true));
    await batch.commit();
  }

  Future<Progress?> loadProgress(String uid) async {
    final doc = await _db.collection('users').doc(uid).get();
    final data = doc.data();
    return data == null ? null : Progress.fromMap(data);
  }

  Future<void> saveProgress(String uid, Progress p, String name, String? email) =>
      _db.collection('users').doc(uid).set(
          {...p.toMap(), 'name': name, 'email': email, 'lastActive': DateTime.now().millisecondsSinceEpoch},
          SetOptions(merge: true));

  /// Leaderboard entries, posts made on Android, then the profile itself.
  Future<void> deleteUserData(String uid) async {
    final userRef = _db.collection('users').doc(uid);
    final user = await userRef.get();
    final boards = user.data()?['boards'];
    final posts = await _db.collection('posts').where('authorUid', isEqualTo: uid).limit(1000).get();
    final refs = <DocumentReference>[
      if (boards is List)
        for (final key in boards.whereType<String>())
          _db.collection('leaderboards').doc(key).collection('entries').doc(uid),
      for (final post in posts.docs) post.reference,
      userRef, // last: if anything fails, the record of what to clean up survives
    ];
    for (var from = 0; from < refs.length; from += 400) {
      final batch = _db.batch();
      for (final ref in refs.skip(from).take(400)) {
        batch.delete(ref);
      }
      await batch.commit();
    }
  }
}
