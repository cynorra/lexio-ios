import 'package:flutter/material.dart';
import '../app.dart';
import '../logic.dart';
import '../models.dart';
import '../strings.dart';
import '../theme.dart';

/// The courtroom. Cases are English, so the dialogue labels are too.
class SimulationScreen extends StatefulWidget {
  const SimulationScreen(this.lawCase, {super.key, required this.isDefense});
  final LawCase lawCase;
  final bool isDefense;

  @override
  State<SimulationScreen> createState() => _SimulationScreenState();
}

class _SimulationScreenState extends State<SimulationScreen> {
  late final Trial _trial = Trial(widget.lawCase, isDefense: widget.isDefense);
  final _scroll = ScrollController();

  String _s(String key, [List<Object> args = const []]) => t(key, args, 'en');

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _choose(Choice choice) {
    setState(() => _trial.choose(choice));
    if (_trial.finished) {
      final m = Scope.of(context);
      m.update(_trial.applyTo(m.progress));
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      _scroll.animateTo(_scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 400), curve: Curves.easeOut);
    });
  }

  Widget _bubble(String sender, String text, {bool mine = false}) => Align(
        alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.82),
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
              color: mine ? accent.withValues(alpha: 0.16) : context.palette.card,
              border: Border.all(color: mine ? accent : context.palette.border),
              borderRadius: BorderRadius.circular(16)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (sender.isNotEmpty)
              Text(sender,
                  style: TextStyle(color: context.palette.muted, fontSize: 11, fontWeight: FontWeight.w700)),
            Text(text),
          ]),
        ),
      );

  Widget _verdict() {
    const labels = ['sim_metric_argument', 'sim_metric_evidence', 'sim_metric_analysis', 'sim_metric_statutory'];
    final metrics = _trial.metrics;
    return Panel(
      border: _trial.won ? context.palette.green : context.palette.red,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('⚖️ ${_s('sim_verdict_title')}', style: serif(22)),
        const SizedBox(height: 10),
        Text(_trial.verdict, style: const TextStyle(height: 1.45)),
        const SizedBox(height: 16),
        for (var i = 0; i < labels.length; i++) ...[
          Row(children: [Expanded(child: Text(_s(labels[i]))), Text('${metrics[i]}%')]),
          const SizedBox(height: 4),
          LinearProgressIndicator(value: metrics[i] / 100, minHeight: 6, borderRadius: BorderRadius.circular(4)),
          const SizedBox(height: 10),
        ],
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.lawCase;
    final opponent = _s(widget.isDefense ? 'sim_role_prosecutor' : 'sim_role_defense');
    return Scaffold(
      appBar: AppBar(
        title: Text(c.title, style: serif(18), overflow: TextOverflow.ellipsis),
        actions: [
          Padding(
              padding: const EdgeInsets.only(right: 14),
              child: Center(
                  child: Text(_s(widget.isDefense ? 'sim_role_defense' : 'sim_role_prosecutor'),
                      style: const TextStyle(color: accent, fontSize: 12, fontWeight: FontWeight.w700)))),
        ],
      ),
      body: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
                _trial.finished
                    ? _s('sim_verdict_announced')
                    : _s('sim_stage_label', [_trial.picked.length + 1, _trial.step.name]),
                style: TextStyle(color: context.palette.text2)),
          ),
          const SizedBox(height: 8),
          LinearProgressIndicator(value: _trial.picked.length / c.steps.length, minHeight: 3),
          Expanded(
            child: ListView(controller: _scroll, padding: const EdgeInsets.all(16), children: [
              _bubble(_s('sim_system_label'), '${_s('sim_case_summary')} ${c.full}'),
              _bubble(_s('sim_system_label'), '${_s('sim_case_evidence')}\n${c.evidence.map((e) => '• $e').join('\n')}'),
              for (final choice in _trial.picked) ...[
                _bubble('', choice.text, mine: true),
                if (choice.response.isNotEmpty) _bubble(opponent, choice.response),
              ],
              if (_trial.finished) _verdict(),
            ]),
          ),
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.42),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: Column(children: [
                if (_trial.finished)
                  FilledButton(onPressed: () => Navigator.pop(context), child: Text(t('btn_close')))
                else
                  for (final choice in _trial.step.choices(widget.isDefense))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: OutlinedButton(
                          onPressed: () => _choose(choice),
                          style: OutlinedButton.styleFrom(
                              alignment: Alignment.centerLeft, padding: const EdgeInsets.all(14)),
                          child: SizedBox(width: double.infinity, child: Text(choice.text))),
                    ),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}
