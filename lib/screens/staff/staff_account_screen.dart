import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../state/app_state.dart';
import '../login_screen.dart';
import 'staff_widgets.dart';

/// Account page for placement officers and admins: details, edit name, log out.
class StaffAccountScreen extends StatefulWidget {
  const StaffAccountScreen({super.key});

  @override
  State<StaffAccountScreen> createState() => _StaffAccountScreenState();
}

class _StaffAccountScreenState extends State<StaffAccountScreen> {
  late final _name = TextEditingController(
    text: context.read<AppState>().profile?.name ?? '',
  );

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _logOut() async {
    await context.read<AppState>().logOut();
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final p = state.profile;
    if (p == null) return const SizedBox.shrink();
    return StaffPage(
      title: 'Account',
      showBack: true,
      children: [
        StaffCard(
          child: Row(
            children: [
              InitialsAvatar(p.name, radius: 28),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      p.name,
                      style: GoogleFonts.inter(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      p.email,
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    RoleChip(p.role),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        AppTextField(
          label: 'Display name',
          hint: 'Your name',
          controller: _name,
        ),
        const SizedBox(height: 12),
        PrimaryButton(
          label: 'Save name',
          onTap: () async {
            final name = _name.text.trim();
            if (name.length < 2) return;
            await state.updateProfile(p.copyWith(name: name));
            if (!context.mounted) return;
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(const SnackBar(content: Text('Name updated')));
          },
        ),
        const SizedBox(height: 12),
        OutlineButton2(
          label: 'Log Out',
          icon: Icons.logout_rounded,
          onTap: _logOut,
        ),
        const SizedBox(height: 24),
        Text(
          'Staff data here is a demo campus plus accounts used on this phone. '
          'Connect a server to share it across devices.',
          style: GoogleFonts.inter(
            fontSize: 12,
            height: 1.4,
            color: AppColors.textMuted,
          ),
        ),
      ],
    );
  }
}
