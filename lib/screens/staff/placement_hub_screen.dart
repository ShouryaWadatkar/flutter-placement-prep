import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/widgets.dart';
import '../../state/campus_store.dart';
import 'drives_screen.dart';
import 'notices_screen.dart';
import 'officer_dashboard_screen.dart';
import 'students_screen.dart';
import 'staff_widgets.dart';

/// Admin's door into the placement-officer tools.
class PlacementHubScreen extends StatelessWidget {
  const PlacementHubScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final campus = context.watch<CampusStore>();
    void open(Widget w) =>
        Navigator.push(context, MaterialPageRoute(builder: (_) => w));
    return StaffPage(
      title: 'Placement',
      subtitle: 'Everything a placement officer can do',
      children: [
        CategoryCard(
          icon: Icons.dashboard_outlined,
          title: 'Officer dashboard',
          subtitle: 'Batch snapshot and students needing attention',
          onTap: () => open(const OfficerDashboardScreen(standalone: true)),
        ),
        const SizedBox(height: 12),
        CategoryCard(
          icon: Icons.groups_outlined,
          title: 'Students',
          subtitle: 'Search, filter and open any student',
          badge: '${campus.students.length}',
          onTap: () => open(const StudentsScreen(standalone: true)),
        ),
        const SizedBox(height: 12),
        CategoryCard(
          icon: Icons.work_outline_rounded,
          title: 'Placement drives',
          subtitle: 'Post drives and see who is eligible',
          badge: '${campus.drives.where((d) => d.isOpen).length} open',
          onTap: () => open(const DrivesScreen(standalone: true)),
        ),
        const SizedBox(height: 12),
        CategoryCard(
          icon: Icons.campaign_outlined,
          title: 'Notices',
          subtitle: 'Announcements shown on student Home screens',
          badge: '${campus.announcements.length}',
          onTap: () => open(const NoticesScreen(standalone: true)),
        ),
      ],
    );
  }
}
