import 'package:flutter/material.dart';
import '../app.dart';
import '../models.dart';
import '../share.dart';
import '../strings.dart';
import '../theme.dart';
import 'login.dart';

class LeaderboardScreen extends StatefulWidget {
  const LeaderboardScreen({super.key});
  @override
  State<LeaderboardScreen> createState() => _LeaderboardScreenState();
}

class _LeaderboardScreenState extends State<LeaderboardScreen> {
  String _interval = 'daily';

  @override
  Widget build(BuildContext context) {
    final m = Scope.of(context);
    final user = m.account.member;
    return ListView(padding: const EdgeInsets.all(20), children: [
      Text(t('leaderboard_title'), style: serif(30)),
      const SizedBox(height: 14),
      SegmentedButton<String>(
        showSelectedIcon: false,
        segments: [
          for (final i in ['daily', 'weekly', 'monthly']) ButtonSegment(value: i, label: Text(t('tab_$i'))),
        ],
        selected: {_interval},
        onSelectionChanged: (s) => setState(() => _interval = s.first),
      ),
      const SizedBox(height: 14),
      if (user == null) ...[
        Text(t('guest_note'), style: TextStyle(color: context.palette.text2)),
        const SizedBox(height: 12),
        SignInButtons(model: m),
        const SizedBox(height: 16),
      ],
      Loader<List<LeaderEntry>>(
        key: ValueKey('$_interval|${user?.uid}|${m.progress.score}'),
        load: () => m.repo.leaderboard(_interval, user?.uid ?? '', t('leaderboard_default_name')),
        failed: t('leaderboard_load_failed'),
        empty: t('leaderboard_empty'),
        builder: (context, entries) => Column(children: [
          for (final e in entries)
            Panel(
              border: e.isMe ? accent : null,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
              child: Row(children: [
                SizedBox(width: 34, child: Text('${e.rank}', style: serif(18))),
                Expanded(child: Text(e.isMe ? '${e.name}${t('you_suffix')}' : e.name, overflow: TextOverflow.ellipsis)),
                Text(t('leaderboard_points_suffix', [e.score]),
                    style: const TextStyle(fontWeight: FontWeight.w700)),
              ]),
            ),
        ]),
      ),
      const SizedBox(height: 8),
      OutlinedButton.icon(
          onPressed: () => invite(context), icon: const Icon(Icons.ios_share), label: Text(t('invite_leaderboard'))),
    ]);
  }
}
