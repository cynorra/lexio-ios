import 'package:flutter/material.dart';
import 'package:in_app_review/in_app_review.dart';
import 'package:url_launcher/url_launcher.dart';
import '../ads.dart';
import '../app.dart';
import '../links.dart';
import '../logic.dart';
import '../model.dart';
import '../models.dart';
import '../reminders.dart';
import '../share.dart';
import '../strings.dart';
import '../theme.dart';
import 'login.dart';

const _languageNames = {
  'en': 'English 🇬🇧',
  'tr': 'Türkçe 🇹🇷',
  'de': 'Deutsch 🇩🇪',
  'fr': 'Français 🇫🇷',
  'es': 'Español 🇪🇸',
  'it': 'Italiano 🇮🇹',
};

Future<String?> _pick(BuildContext context, String title, Map<String, String> options) => showDialog<String>(
      context: context,
      builder: (dialog) => SimpleDialog(title: Text(title), children: [
        for (final e in options.entries)
          SimpleDialogOption(onPressed: () => Navigator.pop(dialog, e.key), child: Text(e.value)),
      ]),
    );

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  Widget _stat(String value, String label) => Expanded(
        child: Panel(
          child: Column(children: [
            Text(value, style: serif(28, color: accent)),
            Text(label, textAlign: TextAlign.center, style: TextStyle(color: context.palette.text2, fontSize: 12)),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final m = Scope.of(context);
    final p = m.progress;
    final user = m.account.member;
    final badges = [
      ('⚖️', 'badge_first_win', p.casesSolved >= 1),
      ('🔥', 'badge_streak_3', p.streak >= 3),
      ('🛡️', 'badge_score_500', p.score >= 500),
      ('👑', 'badge_supreme', p.score >= 1000),
    ];
    final hourLabel = Reminders.manualHour(m.prefs) < 0
        ? t('reminder_time_auto', [Reminders.hour(m.prefs)])
        : '${Reminders.hour(m.prefs).toString().padLeft(2, '0')}:00';
    return ListView(padding: const EdgeInsets.all(20), children: [
      Text(t('profile_title'), style: serif(30)),
      const SizedBox(height: 14),
      Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(m.displayName, style: serif(22)),
          if (user?.email != null) Text(user!.email!, style: TextStyle(color: context.palette.text2)),
          const SizedBox(height: 6),
          Text(t(rankKey(p.score)), style: const TextStyle(color: accent, fontWeight: FontWeight.w700)),
          if (user != null)
            TextButton(
              style: TextButton.styleFrom(padding: EdgeInsets.zero),
              onPressed: () => _editInstagram(m),
              child: Text(p.instagram == null
                  ? t('instagram_handle_placeholder')
                  : t('instagram_handle_prefix', [p.instagram!])),
            ),
        ]),
      ),
      if (user == null) ...[
        Text(t('guest_note'), style: TextStyle(color: context.palette.text2)),
        const SizedBox(height: 12),
        SignInButtons(model: m),
        const SizedBox(height: 16),
      ],
      Row(children: [
        _stat('${p.score}', t('profile_score_label')),
        const SizedBox(width: 12),
        _stat('${p.casesSolved}', t('profile_cases_label')),
      ]),
      OutlinedButton.icon(
          onPressed: () => shareText(
              context,
              '${t('instagram_share_text', [t(rankKey(p.score)), p.score, p.streak])}'
              '${p.instagram == null ? '' : t('instagram_share_handle_line', [p.instagram!])}$appStoreUrl'),
          icon: const Icon(Icons.ios_share),
          label: Text(t('share_action'))),
      const SizedBox(height: 20),
      Text(t('profile_badges_header'), style: serif(20)),
      const SizedBox(height: 10),
      for (final (icon, key, unlocked) in badges)
        Opacity(
          opacity: unlocked ? 1 : 0.45,
          child: Panel(
            child: Row(children: [
              Text(icon, style: const TextStyle(fontSize: 28)),
              const SizedBox(width: 14),
              Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t('${key}_title'), style: const TextStyle(fontWeight: FontWeight.w700)),
                Text(t('${key}_desc'), style: TextStyle(color: context.palette.text2, fontSize: 13)),
              ])),
            ]),
          ),
        ),
      const SizedBox(height: 10),
      ListTile(
        title: Text(t('profile_jurisdiction_label')),
        subtitle: Text(t('jurisdiction_${m.country.toLowerCase()}')),
        onTap: () async {
          final picked = await _pick(context, t('jurisdiction_dialog_title'),
              {for (final c in jurisdictions) c: t('jurisdiction_${c.toLowerCase()}')});
          if (picked != null) await m.setCountry(picked);
        },
      ),
      ListTile(
        title: Text(t('language_label')),
        subtitle: Text(_languageNames[m.language]!),
        onTap: () async {
          final picked = await _pick(context, t('language_label'), _languageNames);
          if (picked != null) {
            await m.setLanguage(picked);
            if (Reminders.enabled(m.prefs)) await Reminders.schedule(m.prefs);
          }
        },
      ),
      SwitchListTile(title: Text(t('dark_theme_label')), value: m.darkTheme, onChanged: m.setDarkTheme),
      SwitchListTile(
        title: Text(t('notif_settings_label')),
        value: Reminders.enabled(m.prefs),
        onChanged: (on) async {
          final messenger = ScaffoldMessenger.of(context);
          if (!on) {
            await Reminders.disable(m.prefs);
          } else if (!await Reminders.enable(m.prefs)) {
            messenger.showSnackBar(SnackBar(content: Text(t('reminder_denied'))));
          }
          if (mounted) setState(() {});
        },
      ),
      if (Reminders.enabled(m.prefs))
        ListTile(
          title: Text(t('reminder_time_label')),
          subtitle: Text(hourLabel),
          onTap: () async {
            final picked = await _pick(context, t('reminder_time_dialog_title'), {
              '-1': t('reminder_time_auto_option'),
              for (var h = Reminders.minHour; h <= Reminders.maxHour; h++) '$h': '${h.toString().padLeft(2, '0')}:00',
            });
            if (picked == null) return;
            await m.prefs.setInt('reminder_hour', int.parse(picked));
            await Reminders.schedule(m.prefs);
            if (mounted) setState(() {});
          },
        ),
      ListTile(title: Text(t('settings_invite')), onTap: () => invite(context)),
      ListTile(
          title: Text(t('settings_rate')),
          onTap: () => InAppReview.instance.openStoreListing(appStoreId: appStoreId)),
      if (Ads.privacyOptionsRequired)
        ListTile(title: Text(t('btn_ad_privacy')), onTap: Ads.showPrivacyOptions),
      ListTile(title: Text(t('btn_privacy_policy')), onTap: () => launchUrl(Uri.parse(privacyUrl))),
      ListTile(title: Text(t('btn_contact')), onTap: () => launchUrl(Uri(scheme: 'mailto', path: supportEmail, query: 'subject=Lexio'))),
      if (user != null) ...[
        ListTile(title: Text(t('btn_sign_out')), onTap: m.signOut),
        ListTile(
            title: Text(t('btn_delete_account'), style: TextStyle(color: context.palette.red)),
            onTap: () => _delete(m)),
      ] else
        ListTile(title: Text(t('btn_sign_in')), onTap: m.signOut),
      const SizedBox(height: 16),
      Text(t('legal_disclaimer'), style: TextStyle(color: context.palette.muted, fontSize: 12)),
      const SizedBox(height: 8),
      Text(t('settings_version', ['1.0.0']), style: TextStyle(color: context.palette.muted, fontSize: 12)),
    ]);
  }

  Future<void> _editInstagram(AppModel m) async {
    final input = TextEditingController(text: m.progress.instagram ?? '');
    final value = await showDialog<String>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(t('instagram_handle_dialog_title')),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(t('instagram_handle_dialog_message')),
          TextField(controller: input, decoration: InputDecoration(hintText: t('instagram_handle_hint'))),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog), child: Text(t('btn_cancel'))),
          TextButton(onPressed: () => Navigator.pop(dialog, input.text), child: Text(t('btn_save'))),
        ],
      ),
    );
    if (value == null) return;
    final handle = value.trim().replaceAll('@', '');
    m.update(m.progress.withInstagram(handle.isEmpty ? null : handle));
  }

  Future<void> _delete(AppModel m) async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(t('delete_account_title')),
        content: Text(t('delete_account_message')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog, false), child: Text(t('btn_cancel'))),
          TextButton(onPressed: () => Navigator.pop(dialog, true), child: Text(t('delete_account_confirm'))),
        ],
      ),
    );
    if (sure != true || !mounted) return;
    // The screen is rebuilt on success, so keep the messenger from before.
    final messenger = ScaffoldMessenger.of(context);
    try {
      await m.deleteAccount();
      messenger.showSnackBar(SnackBar(content: Text(t('account_deleted_toast'))));
    } catch (e) {
      debugPrint('Account deletion failed: $e');
      messenger.showSnackBar(SnackBar(content: Text(t('delete_account_failed'))));
    }
  }
}
