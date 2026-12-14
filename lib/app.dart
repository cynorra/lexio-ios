import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'ads.dart';
import 'model.dart';
import 'screens/cases.dart';
import 'screens/leaderboard.dart';
import 'screens/login.dart';
import 'screens/profile.dart';
import 'screens/quiz.dart';
import 'screens/study.dart';
import 'shots.dart';
import 'strings.dart';
import 'theme.dart';

/// Gives every screen the model and rebuilds it on change.
class Scope extends InheritedNotifier<AppModel> {
  const Scope({super.key, required AppModel model, required super.child}) : super(notifier: model);
  static AppModel of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<Scope>()!.notifier!;
}

class LexioApp extends StatelessWidget {
  const LexioApp(this.model, {super.key});
  final AppModel model;

  @override
  Widget build(BuildContext context) => Scope(
        model: model,
        child: Builder(builder: (context) {
          final m = Scope.of(context);
          return MaterialApp(
            title: 'Lexio',
            debugShowCheckedModeBanner: false,
            theme: appTheme(m.darkTheme),
            locale: Locale(m.language),
            supportedLocales: [for (final code in supportedLanguages) Locale(code)],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            // Keyed so signing in or out never leaves a pushed screen behind.
            key: ValueKey(m.entered),
            home: m.entered ? const Home() : const LoginScreen(),
          );
        }),
      );
}

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  int _tab = shot == 'study' ? 1 : 0;

  @override
  void initState() {
    super.initState();
    if (shot == 'quiz') {
      WidgetsBinding.instance.addPostFrameCallback((_) =>
          Navigator.of(context).push(MaterialPageRoute(builder: (_) => const QuizScreen(QuizMode.daily))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final m = Scope.of(context);
    // Country and language changes reload the content tabs.
    final key = '${m.country}|${m.language}';
    final tabs = [
      CasesScreen(key: ValueKey('cases|$key')),
      StudyScreen(key: ValueKey('study|$key')),
      LeaderboardScreen(key: ValueKey('board|$key')),
      const ProfileScreen(),
    ];
    return Scaffold(
      body: SafeArea(bottom: false, child: tabs[_tab]),
      bottomNavigationBar: Column(mainAxisSize: MainAxisSize.min, children: [
        const BannerSlot(),
        NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: (i) => setState(() => _tab = i),
          destinations: [
            NavigationDestination(icon: const Icon(Icons.gavel), label: t('nav_cases')),
            NavigationDestination(icon: const Icon(Icons.menu_book_outlined), label: t('nav_study')),
            NavigationDestination(icon: const Icon(Icons.emoji_events_outlined), label: t('nav_leaderboard')),
            NavigationDestination(icon: const Icon(Icons.person_outline), label: t('nav_profile')),
          ],
        ),
      ]),
    );
  }
}
