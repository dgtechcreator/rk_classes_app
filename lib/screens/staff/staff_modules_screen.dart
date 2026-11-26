import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/session.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../deleted/deleted_records_screen.dart';
import '../expenses/expense_list_screen.dart';
import '../faculty/faculty_list_screen.dart';
import '../classrooms/classroom_screen.dart';
import '../fee_followup/fee_followup_screen.dart';
import '../study_followup/study_followup_screen.dart';
import '../fee_structure/fee_structure_list_screen.dart';
import '../teacher_attendance/my_attendance_log_screen.dart';
import '../fees/fee_collect_search_screen.dart';
import '../finance/finance_dashboard_screen.dart';
import '../marks/marks_entry_screen.dart';
import '../masters/masters_screen.dart';
import '../students/student_list_screen.dart';
import '../teacher_attendance/teacher_attendance_mark_screen.dart';
import '../teacher_payment/teacher_payment_list_screen.dart';
import '../attendance/attendance_mark_screen.dart';
import '../marks/test_report_screen.dart';
import '../marks/top_students_screen.dart';
import '../notes/notes_list_screen.dart';
import '../lectures/lecture_list_screen.dart';
import '../lectures/lecture_summary_screen.dart';
import '../lectures/my_lectures_screen.dart';
import '../users/class_rep_list_screen.dart';
import '../users/parent_accounts_screen.dart';
import '../users/user_list_screen.dart';
import 'coming_soon_screen.dart';
import 'tasks_notifications_screen.dart';
import '../teacher_payment/teacher_payment_summary_screen.dart';
import '../discontinued/discontinued_list_screen.dart';
import '../users/roles_access_screen.dart';

class ModuleDef {
  const ModuleDef(this.label, this.icon, this.permKey, this.group, {this.screenBuilder, this.visibleWhen});
  final String label;
  final IconData icon;
  final String? permKey; // null = always visible to any staff login
  final String group;
  final WidgetBuilder? screenBuilder; // null = "coming soon" placeholder

  /// Extra rule on top of [permKey] (e.g. a screen meant only for the Teacher role).
  final bool Function(Session session)? visibleWhen;

  bool isVisibleTo(Session s) => (permKey == null || s.hasPerm(permKey!)) && (visibleWhen?.call(s) ?? true);
}

Color groupColor(String group) {
  switch (group) {
    case 'Academics': return AppColors.info;
    case 'Finance': return AppColors.success;
    case 'Staff': return AppColors.warning;
    case 'Admin': return AppColors.violet;
    default: return AppColors.primary;
  }
}

IconData groupIcon(String group) {
  switch (group) {
    case 'Academics': return Icons.menu_book_rounded;
    case 'Finance': return Icons.account_balance_wallet_rounded;
    case 'Staff': return Icons.badge_rounded;
    case 'Admin': return Icons.shield_rounded;
    default: return Icons.apps_rounded;
  }
}

final allModules = [
  ModuleDef('Students', Icons.groups_outlined, 'student_view', 'Academics', screenBuilder: (_) => const StudentListScreen()),
  ModuleDef('Attendance', Icons.event_available_outlined, 'attendance_entry', 'Academics', screenBuilder: (_) => const AttendanceMarkScreen()),
  ModuleDef('Marks', Icons.grade_outlined, 'marks_entry', 'Academics', screenBuilder: (_) => const MarksEntryScreen()),
  ModuleDef('Test Reports', Icons.assessment_outlined, 'marks_report', 'Academics', screenBuilder: (_) => const TestReportScreen()),
  ModuleDef('Top Students', Icons.emoji_events_outlined, 'marks_topstudents', 'Academics', screenBuilder: (_) => const TopStudentsScreen()),
  ModuleDef('Notes & Papers', Icons.description_outlined, 'class_notes', 'Academics', screenBuilder: (_) => const NotesListScreen()),
  ModuleDef('Lecture Schedule', Icons.calendar_view_week_outlined, 'lecture_schedule', 'Academics', screenBuilder: (_) => const LectureListScreen()),
  ModuleDef('Lecture Summary', Icons.pie_chart_outline, 'lecture_summary', 'Academics', screenBuilder: (_) => const LectureSummaryScreen()),
  ModuleDef('Classrooms', Icons.meeting_room_outlined, 'lecture_schedule', 'Academics', screenBuilder: (_) => const ClassroomScreen()),
  ModuleDef('My Lectures', Icons.menu_book_outlined, null, 'Academics',
      screenBuilder: (_) => const MyLecturesScreen(),
      visibleWhen: (s) => !s.isAdmin && s.roleName.toLowerCase().contains('teacher')),
  ModuleDef('Study Follow-up', Icons.menu_book_outlined, 'study_followup', 'Academics', screenBuilder: (_) => const StudyFollowupScreen()),
  ModuleDef('Discontinued', Icons.person_off_outlined, 'discontinued_students', 'Academics', screenBuilder: (_) => const DiscontinuedListScreen()),
  ModuleDef('Fees', Icons.payments_outlined, 'fee_collection', 'Finance', screenBuilder: (_) => const FeeCollectSearchScreen()),
  ModuleDef('Fee Structure', Icons.account_tree_outlined, 'fee_structure', 'Finance', screenBuilder: (_) => const FeeStructureListScreen()),
  ModuleDef('Fee Heads', Icons.receipt_long_outlined, 'fee_structure', 'Finance', screenBuilder: (_) => const FeeStructureListScreen(headsOnly: true)),
  ModuleDef('Fee Follow-up', Icons.phone_in_talk_outlined, 'fees_due', 'Finance', screenBuilder: (_) => const FeeFollowupScreen()),
  ModuleDef('Expenses', Icons.request_quote_outlined, 'expenses_view', 'Finance', screenBuilder: (_) => const ExpenseListScreen()),
  ModuleDef('Finance', Icons.pie_chart_outline, 'finance_view', 'Finance', screenBuilder: (_) => const FinanceDashboardScreen()),
  ModuleDef('Faculty', Icons.school_outlined, 'faculty_view', 'Staff', screenBuilder: (_) => const FacultyListScreen()),
  ModuleDef('Teacher Attendance', Icons.badge_outlined, 'teacher_attendance', 'Staff', screenBuilder: (_) => const TeacherAttendanceMarkScreen()),
  ModuleDef('Teacher Payment', Icons.currency_rupee, 'teacher_payment', 'Staff', screenBuilder: (_) => const TeacherPaymentListScreen()),
  ModuleDef('My Attendance', Icons.fact_check_outlined, null, 'Staff',
      screenBuilder: (_) => const MyAttendanceLogScreen(),
      visibleWhen: (s) => !s.isAdmin && s.roleName.toLowerCase().contains('teacher')),
  ModuleDef('My Payments', Icons.account_balance_wallet_outlined, null, 'Staff',
      screenBuilder: (_) => const TeacherPaymentSummaryScreen(mine: true),
      visibleWhen: (s) => !s.isAdmin && s.roleName.toLowerCase().contains('teacher')),
  ModuleDef('Masters', Icons.settings_outlined, 'masters_view', 'Admin', screenBuilder: (_) => const MastersScreen()),
  ModuleDef('Users', Icons.admin_panel_settings_outlined, 'users_view', 'Admin', screenBuilder: (_) => const UserListScreen()),
  ModuleDef('Roles & Access', Icons.rule_folder_outlined, null, 'Admin',
      screenBuilder: (_) => const RolesAccessScreen(),
      visibleWhen: (s) => s.isAdmin),   // server side is admin-only too
  ModuleDef('Class Reps', Icons.shield_outlined, 'users_view', 'Admin',
      screenBuilder: (_) => const ClassRepListScreen(),
      visibleWhen: (s) => s.isAdmin),   // server side is admin-only too
  ModuleDef('Parent Accounts', Icons.family_restroom_outlined, null, 'Admin',
      screenBuilder: (_) => const ParentAccountsScreen(),
      visibleWhen: (s) => s.isAdmin),   // server side is admin-only too
  ModuleDef('Deleted Records', Icons.restore_from_trash_outlined, 'deleted_records', 'Admin', screenBuilder: (_) => const DeletedRecordsScreen()),
  ModuleDef('Tasks', Icons.checklist_outlined, null, 'Admin',
      screenBuilder: (_) => const TasksNotificationsScreen(),
      visibleWhen: (s) => !s.isClassRep),
];

const groupOrder = ['Academics', 'Finance', 'Staff', 'Admin'];

/// The full, searchable module directory for staff — everything permission-gated that used to live
/// crammed into the Home screen's grid now lives here as its own bottom-nav tab, so Home can stay a
/// quick "what matters right now" surface instead of a 14-icon wall.
class StaffModulesScreen extends StatefulWidget {
  const StaffModulesScreen({super.key});

  @override
  State<StaffModulesScreen> createState() => _StaffModulesScreenState();
}

class _StaffModulesScreenState extends State<StaffModulesScreen> {
  final _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<Session>();
    final visible = allModules.where((m) => m.isVisibleTo(session)).toList();
    final filtered = _query.isEmpty
        ? visible
        : visible.where((m) => m.label.toLowerCase().contains(_query.toLowerCase())).toList();

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        bottom: false,
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Modules', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 2),
                    const Text('Everything you have access to, in one place.', style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _searchCtrl,
                      onChanged: (v) => setState(() => _query = v),
                      decoration: InputDecoration(
                        hintText: 'Search modules…',
                        prefixIcon: const Icon(Icons.search_rounded, color: AppColors.textMuted),
                        suffixIcon: _query.isEmpty
                            ? null
                            : IconButton(
                                icon: const Icon(Icons.close_rounded, size: 18),
                                onPressed: () => setState(() { _searchCtrl.clear(); _query = ''; }),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (filtered.isEmpty)
              const SliverFillRemaining(
                hasScrollBody: false,
                child: EmptyState(message: 'No modules match your search.', icon: Icons.search_off_rounded),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    for (final group in groupOrder) ..._buildGroup(group, filtered),
                  ]),
                ),
              ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildGroup(String group, List<ModuleDef> filtered) {
    final items = filtered.where((m) => m.group == group).toList();
    if (items.isEmpty) return const [];
    final color = groupColor(group);
    return [
      Padding(
        padding: const EdgeInsets.only(bottom: 10, top: 4),
        child: Row(
          children: [
            Container(
              width: 26, height: 26,
              decoration: BoxDecoration(color: color.withValues(alpha: 0.13), borderRadius: BorderRadius.circular(8)),
              child: Icon(groupIcon(group), size: 14, color: color),
            ),
            const SizedBox(width: 8),
            Text(group, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
          ],
        ),
      ),
      GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: items.length,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, mainAxisSpacing: 10, crossAxisSpacing: 10, childAspectRatio: 1.12),
        itemBuilder: (_, i) => _ModuleTile(module: items[i]),
      ),
      const SizedBox(height: 10),
    ];
  }
}

class _ModuleTile extends StatelessWidget {
  const _ModuleTile({required this.module});
  final ModuleDef module;

  @override
  Widget build(BuildContext context) {
    return IconTile(
      icon: module.icon,
      label: module.label,
      color: groupColor(module.group),
      onTap: () => Navigator.of(context).push(MaterialPageRoute(
        builder: module.screenBuilder ?? (_) => ComingSoonScreen(title: module.label, icon: module.icon),
      )),
    );
  }
}
