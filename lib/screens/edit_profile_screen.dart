import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../core/validators.dart';
import '../core/widgets.dart';
import '../models/user_data.dart';
import '../state/app_state.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  late final UserProfile _profile = context.read<AppState>().profile!;
  late final _name = TextEditingController(text: _profile.name);
  late final _college = TextEditingController(text: _profile.college);
  late final _course = TextEditingController(text: _profile.course);
  late final _year = TextEditingController(text: _profile.year);
  late final _branch = TextEditingController(text: _profile.branch);
  late final _email = TextEditingController(text: _profile.email);
  String? _nameError;

  @override
  void dispose() {
    for (final c in [_name, _college, _course, _year, _branch, _email]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _nameError = Validators.name(_name.text));
    if (_nameError != null) return;
    await context.read<AppState>().updateProfile(
      _profile.copyWith(
        name: _name.text.trim(),
        college: _college.text.trim(),
        course: _course.text.trim(),
        year: _year.text.trim(),
        branch: _branch.text.trim(),
      ),
    );
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Profile updated')));
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Edit Profile'),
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
        actions: [
          TextButton(
            onPressed: _save,
            child: Text(
              'Save',
              style: GoogleFonts.inter(
                color: AppColors.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Column(
          children: [
            const SizedBox(height: 16),
            Container(
              width: 80,
              height: 80,
              alignment: Alignment.center,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.primaryLight,
              ),
              child: Text(
                _profile.initials,
                style: GoogleFonts.inter(
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primary,
                ),
              ),
            ),
            const SizedBox(height: 24),
            AppTextField(
              label: 'Full Name',
              hint: 'Your name',
              controller: _name,
              errorText: _nameError,
            ),
            const SizedBox(height: 16),
            AppTextField(
              label: 'Email',
              hint: _profile.email,
              controller: _email,
              enabled: false,
            ),
            const SizedBox(height: 16),
            AppTextField(
              label: 'College / University',
              hint: 'National Institute of Technology',
              controller: _college,
            ),
            const SizedBox(height: 16),
            AppTextField(label: 'Course', hint: 'B.Tech', controller: _course),
            const SizedBox(height: 16),
            AppTextField(
              label: 'Year of Study',
              hint: '4th Year',
              controller: _year,
            ),
            const SizedBox(height: 16),
            AppTextField(
              label: 'Branch / Specialization',
              hint: 'Computer Science & Engineering',
              controller: _branch,
            ),
            const SizedBox(height: 32),
            PrimaryButton(label: 'Save Changes', onTap: _save),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}
