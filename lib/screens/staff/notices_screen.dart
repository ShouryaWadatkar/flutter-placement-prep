import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../models/campus.dart';
import '../../state/app_state.dart';
import '../../state/campus_store.dart';
import 'staff_widgets.dart';

/// Notices staff post for students. Students see them on their Home screen.
class NoticesScreen extends StatelessWidget {
  final bool standalone;
  const NoticesScreen({super.key, this.standalone = false});

  @override
  Widget build(BuildContext context) {
    final notes = context.watch<CampusStore>().announcements;
    return StaffPage(
      title: 'Notices',
      subtitle: 'Shown on every student\'s Home screen',
      showBack: standalone,
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'notices_screen-fab',
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        onPressed: () => showNoticeEditor(context),
        icon: const Icon(Icons.edit_rounded),
        label: Text(
          'New notice',
          style: GoogleFonts.inter(fontWeight: FontWeight.w600),
        ),
      ),
      children: [
        if (notes.isEmpty)
          const EmptyState(
            icon: Icons.campaign_outlined,
            title: 'No notices',
            message: 'Tap "New notice" to post one.',
          ),
        for (final n in notes) ...[
          NoticeCard(notice: n, editable: true),
          const SizedBox(height: 12),
        ],
      ],
    );
  }
}

class NoticeCard extends StatelessWidget {
  final Announcement notice;
  final bool editable;
  const NoticeCard({super.key, required this.notice, this.editable = false});

  @override
  Widget build(BuildContext context) {
    final n = notice;
    return StaffCard(
      onTap: editable ? () => showNoticeEditor(context, existing: n) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (n.pinned) ...[
                const Icon(
                  Icons.push_pin_rounded,
                  size: 16,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 6),
              ],
              Expanded(
                child: Text(
                  n.title,
                  style: GoogleFonts.inter(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              if (editable)
                IconButton(
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(
                    Icons.delete_outline_rounded,
                    size: 20,
                    color: AppColors.textMuted,
                  ),
                  onPressed: () =>
                      context.read<CampusStore>().deleteAnnouncement(n.id),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            n.body,
            style: GoogleFonts.inter(
              fontSize: 13,
              height: 1.4,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '${n.author} · ${relativeDay(n.date)}',
            style: GoogleFonts.inter(fontSize: 12, color: AppColors.textMuted),
          ),
        ],
      ),
    );
  }
}

/// Bottom sheet to write or edit a notice.
Future<void> showNoticeEditor(BuildContext context, {Announcement? existing}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.background,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => _NoticeEditor(existing: existing),
  );
}

class _NoticeEditor extends StatefulWidget {
  final Announcement? existing;
  const _NoticeEditor({this.existing});

  @override
  State<_NoticeEditor> createState() => _NoticeEditorState();
}

class _NoticeEditorState extends State<_NoticeEditor> {
  late final _title = TextEditingController(text: widget.existing?.title ?? '');
  late final _body = TextEditingController(text: widget.existing?.body ?? '');
  late bool _pinned = widget.existing?.pinned ?? false;

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  Future<void> _post() async {
    if (_title.text.trim().isEmpty || _body.text.trim().isEmpty) return;
    final author = context.read<AppState>().profile?.name ?? 'Placement Office';
    await context.read<CampusStore>().saveAnnouncement(
      Announcement(
        id: widget.existing?.id ?? CampusStore.newId('note'),
        title: _title.text.trim(),
        body: _body.text.trim(),
        author: widget.existing?.author ?? author,
        date: widget.existing?.date ?? DateTime.now(),
        pinned: _pinned,
      ),
    );
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        16,
        20,
        20 + MediaQuery.of(context).viewInsets.bottom,
      ),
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
          Text(
            widget.existing == null ? 'New notice' : 'Edit notice',
            style: GoogleFonts.inter(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 16),
          AppTextField(
            label: 'Title',
            hint: 'e.g. Mock test week',
            controller: _title,
          ),
          const SizedBox(height: 12),
          Text(
            'Message',
            style: GoogleFonts.inter(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _body,
            minLines: 3,
            maxLines: 6,
            decoration: const InputDecoration(
              hintText: 'What should students know?',
            ),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: _pinned,
            activeThumbColor: AppColors.primary,
            onChanged: (v) => setState(() => _pinned = v),
            title: Text(
              'Pin to top',
              style: GoogleFonts.inter(
                fontSize: 14,
                color: AppColors.textPrimary,
              ),
            ),
          ),
          const SizedBox(height: 8),
          PrimaryButton(
            label: widget.existing == null ? 'Post notice' : 'Save',
            onTap: _post,
          ),
        ],
      ),
    );
  }
}
