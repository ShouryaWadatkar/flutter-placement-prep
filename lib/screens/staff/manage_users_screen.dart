import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../models/campus.dart';
import '../../state/app_state.dart';
import '../../state/campus_store.dart';
import 'staff_widgets.dart';
import 'student_detail_screen.dart';

/// Admin: every account, with role changes and deactivation.
class ManageUsersScreen extends StatefulWidget {
  const ManageUsersScreen({super.key});

  @override
  State<ManageUsersScreen> createState() => _ManageUsersScreenState();
}

class _ManageUsersScreenState extends State<ManageUsersScreen> {
  String _query = '';
  String _filter = 'All';

  @override
  Widget build(BuildContext context) {
    final users = context.watch<CampusStore>().users;
    final q = _query.toLowerCase();
    final list = users.where((u) {
      final f = switch (_filter) {
        'Students' => u.role == UserRole.student,
        'Officers' => u.role == UserRole.officer,
        'Admins' => u.role == UserRole.admin,
        'Deactivated' => !u.active,
        _ => true,
      };
      return f &&
          (q.isEmpty ||
              u.name.toLowerCase().contains(q) ||
              u.email.contains(q));
    }).toList();

    return StaffPage(
      title: 'Users',
      subtitle: '${users.length} accounts · tap to manage',
      children: [
        StaffSearchField(
          hint: 'Search by name or email',
          onChanged: (v) => setState(() => _query = v),
        ),
        const SizedBox(height: 12),
        FilterChips(
          options: const [
            'All',
            'Students',
            'Officers',
            'Admins',
            'Deactivated',
          ],
          selected: _filter,
          onSelect: (v) => setState(() => _filter = v),
        ),
        const SizedBox(height: 12),
        if (list.isEmpty)
          const EmptyState(
            icon: Icons.person_search_outlined,
            title: 'No accounts',
            message: 'Nothing matches this filter.',
          )
        else
          StaffCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Column(
              children: [
                for (var i = 0; i < list.length; i++) ...[
                  if (i > 0) const Divider(height: 1, color: AppColors.border),
                  _UserRow(user: list[i]),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

class _UserRow extends StatelessWidget {
  final CampusUser user;
  const _UserRow({required this.user});

  @override
  Widget build(BuildContext context) {
    final u = user;
    return InkWell(
      onTap: () => _showManageSheet(context, u),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            Opacity(opacity: u.active ? 1 : 0.4, child: InitialsAvatar(u.name)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    u.name,
                    style: GoogleFonts.inter(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: u.active
                          ? AppColors.textPrimary
                          : AppColors.textMuted,
                      decoration: u.active ? null : TextDecoration.lineThrough,
                    ),
                  ),
                  Text(
                    u.email,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            RoleChip(u.role),
          ],
        ),
      ),
    );
  }
}

void _showManageSheet(BuildContext context, CampusUser u) {
  final me = context.read<AppState>().profile?.email;
  final isMe = u.email == me;
  showModalBottomSheet(
    context: context,
    backgroundColor: AppColors.background,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (sheet) => Consumer<CampusStore>(
      builder: (_, campus, _) {
        final live = campus.users.firstWhere(
          (x) => x.email == u.email,
          orElse: () => u,
        );
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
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
              Row(
                children: [
                  InitialsAvatar(live.name, radius: 24),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          live.name,
                          style: GoogleFonts.inter(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        Text(
                          live.email,
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Text(
                'Role',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: SegmentedButton<UserRole>(
                  segments: [
                    for (final r in UserRole.values)
                      ButtonSegment(
                        value: r,
                        label: Text(
                          r == UserRole.officer ? 'Officer' : r.label,
                        ),
                      ),
                  ],
                  selected: {live.role},
                  onSelectionChanged: isMe
                      ? null
                      : (s) => campus.setRole(live.email, s.first),
                  showSelectedIcon: false,
                ),
              ),
              const SizedBox(height: 12),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: live.active,
                activeThumbColor: AppColors.primary,
                onChanged: isMe ? null : (v) => campus.setActive(live.email, v),
                title: Text(
                  'Account active',
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    color: AppColors.textPrimary,
                  ),
                ),
                subtitle: Text(
                  live.active ? 'Can log in' : 'Blocked from logging in',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
              if (isMe)
                Text(
                  'You can\'t change your own role or deactivate yourself.',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    color: AppColors.textMuted,
                  ),
                ),
              if (live.role == UserRole.student) ...[
                const SizedBox(height: 12),
                OutlineButton2(
                  label: 'View student profile',
                  onTap: () {
                    Navigator.pop(sheet);
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => StudentDetailScreen(email: live.email),
                      ),
                    );
                  },
                ),
              ],
            ],
          ),
        );
      },
    ),
  );
}
