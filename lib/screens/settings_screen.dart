import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../core/widgets.dart';
import '../data/cloud.dart';
import '../data/reminders.dart';
import '../state/app_state.dart';
import 'edit_profile_screen.dart';
import 'login_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  static const version = '1.0.0';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Settings'),
        leading: GestureDetector(
          onTap: () => Navigator.pop(context),
          child: Container(
            margin: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(99),
              border: Border.all(color: AppColors.border),
            ),
            child: const Icon(
              Icons.arrow_back_rounded,
              size: 18,
              color: AppColors.textPrimary,
            ),
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 8),
            const _Heading('ACCOUNT'),
            _Group([
              AppListItem(
                icon: Icons.person_outline_rounded,
                title: 'Edit Profile',
                iconColor: AppColors.primary,
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const EditProfileScreen()),
                ),
              ),
              if (Reminders.supported) const _ReminderTile(),
            ]),
            const SizedBox(height: 20),
            const _Heading('PRIVACY'),
            _Group([
              AppListItem(
                icon: Icons.lock_outline_rounded,
                title: 'Privacy Settings',
                subtitle: 'Your data and deleting your account',
                iconColor: AppColors.primary,
                onTap: () => _privacySheet(context),
              ),
              AppListItem(
                icon: Icons.help_outline_rounded,
                title: 'Help & Support',
                iconColor: AppColors.primary,
                onTap: () => _helpSheet(context),
              ),
            ]),
            const SizedBox(height: 20),
            const _Heading('APP'),
            _Group([
              AppListItem(
                icon: Icons.info_outline_rounded,
                title: 'About Placement Prep',
                iconColor: AppColors.primary,
                onTap: () => showAboutDialog(
                  context: context,
                  applicationName: 'Placement Prep',
                  applicationVersion: version,
                  applicationIcon: const AppLogoIcon(size: 40),
                  children: [
                    const Text(
                      'Aptitude tests, coding practice, mock interviews and a '
                      'resume builder, with a placement office dashboard.',
                    ),
                  ],
                ),
              ),
              AppListItem(
                icon: Icons.check_circle_outline_rounded,
                title: 'App Version',
                iconColor: AppColors.primary,
                trailing: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceVariant,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    version,
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              ),
            ]),
            const SizedBox(height: 32),
            Center(
              child: Text(
                'Crafted for Placement Success',
                style: GoogleFonts.inter(
                  fontSize: 13,
                  color: AppColors.textMuted,
                ),
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  final String text;
  const _Heading(this.text);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(
      text,
      style: GoogleFonts.inter(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        color: AppColors.textMuted,
        letterSpacing: 0.1,
      ),
    ),
  );
}

class _Group extends StatelessWidget {
  final List<Widget> items;
  const _Group(this.items);

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: AppColors.border),
    ),
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: Column(
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const Divider(height: 1, color: AppColors.border),
          items[i],
        ],
      ],
    ),
  );
}

Future<void> _sheet(BuildContext context, String title, List<Widget> body) =>
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.background,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                title,
                style: GoogleFonts.inter(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 12),
              ...body,
            ],
          ),
        ),
      ),
    );

Widget _point(String title, String text) => Padding(
  padding: const EdgeInsets.only(bottom: 14),
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        title,
        style: GoogleFonts.inter(
          fontSize: 14,
          fontWeight: FontWeight.w700,
          color: AppColors.textPrimary,
        ),
      ),
      const SizedBox(height: 3),
      Text(
        text,
        style: GoogleFonts.inter(
          fontSize: 13,
          height: 1.45,
          color: AppColors.textSecondary,
        ),
      ),
    ],
  ),
);

void _privacySheet(BuildContext context) {
  final online = Cloud.instance != null;
  _sheet(context, 'Your data', [
    _point(
      'What we save',
      'Your profile (name, college, branch, year), quiz and interview '
          'scores, and your resume.',
    ),
    _point(
      'Where',
      online
          ? 'On this device and in the app\'s Firebase database, so it follows '
                'you to other devices.'
          : 'Only on this device.',
    ),
    _point(
      'Who can see it',
      'You. Your placement officers and admins see your profile and scores '
          'to help with placements. Nobody else sees your resume.',
    ),
    _point(
      'Voice answers',
      'Mock interview answers are turned into text on your phone. Audio is '
          'never saved.',
    ),
    const SizedBox(height: 8),
    SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        onPressed: () => _confirmDelete(context),
        icon: const Icon(Icons.delete_outline_rounded),
        label: const Text('Delete my account'),
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.error,
          side: const BorderSide(color: AppColors.error),
          minimumSize: const Size(0, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    ),
  ]);
}

Future<void> _confirmDelete(BuildContext context) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (d) => AlertDialog(
      title: const Text('Delete your account?'),
      content: const Text(
        'This permanently deletes your profile, scores, interview history '
        'and resume. It can\'t be undone.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(d, false),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(d, true),
          style: TextButton.styleFrom(foregroundColor: AppColors.error),
          child: const Text('Delete'),
        ),
      ],
    ),
  );
  if (ok != true || !context.mounted) return;
  final error = await context.read<AppState>().deleteAccount();
  if (!context.mounted) return;
  if (error != null) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error)));
    return;
  }
  Navigator.of(context).pushAndRemoveUntil(
    MaterialPageRoute(builder: (_) => const LoginScreen()),
    (_) => false,
  );
}

void _helpSheet(BuildContext context) => _sheet(context, 'Help & Support', [
  _point(
    'How is my readiness score worked out?',
    'It is the average of your last 10 quizzes and interviews. Practise '
        'your weak topics on the Progress tab to raise it fastest.',
  ),
  _point(
    'Why can\'t I log in?',
    'Click the verification link we emailed you first (check spam). Forgot '
        'your password? Use "Forgot Password?" on the log-in screen.',
  ),
  _point(
    'The microphone doesn\'t work in mock interviews',
    'Allow microphone access for the app in your phone settings, or switch '
        'to typing your answers.',
  ),
  _point(
    'I signed up as an officer but see "Waiting for approval"',
    'An admin at your institution must approve staff accounts in Manage '
        'Users. Ask them, then tap Check again.',
  ),
  _point(
    'Something else?',
    'Contact your college placement office. They manage accounts for your '
        'campus.',
  ),
]);

/// Daily practice reminder on/off (FR12 notifications).
class _ReminderTile extends StatefulWidget {
  const _ReminderTile();

  @override
  State<_ReminderTile> createState() => _ReminderTileState();
}

class _ReminderTileState extends State<_ReminderTile> {
  static const _key = 'settings:dailyReminder';
  late bool _on = context.read<AppState>().prefs.getBool(_key) ?? false;
  bool _busy = false;

  Future<void> _toggle(bool on) async {
    setState(() => _busy = true);
    final prefs = context.read<AppState>().prefs;
    final ok = on ? await Reminders.instance.enable() : true;
    if (!on) await Reminders.instance.disable();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _on = on && ok;
    });
    await prefs.setBool(_key, _on);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          !ok
              ? 'Allow notifications for Placement Prep in your phone settings first.'
              : on
              ? "Done. We'll remind you to practise every day at 7 PM."
              : 'Daily reminder turned off.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => AppListItem(
    icon: Icons.notifications_outlined,
    title: 'Daily practice reminder',
    subtitle: 'Every day at 7 PM',
    iconColor: AppColors.primary,
    trailing: Switch(
      value: _on,
      onChanged: _busy ? null : _toggle,
      activeThumbColor: AppColors.primary,
    ),
  );
}
