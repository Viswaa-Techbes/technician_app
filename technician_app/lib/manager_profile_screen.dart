import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'models.dart';
import 'providers/job_providers.dart';
import 'providers/live_technicians_provider.dart';
import 'features/auth/presentation/providers/auth_provider.dart';
import 'widgets.dart';
import 'account_details_screen.dart';
import 'login_screen.dart';
import 'notifications_screen.dart';
import 'widgets/staff_profile_actions.dart';
import 'widgets/staff_support.dart';

class ManagerProfileScreen extends ConsumerWidget {
  const ManagerProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(authProvider);
    final profileState = ref.watch(staffProfileProvider);
    final userName = profileState.value?['name']?.toString() ?? session?.name ?? 'Manager';

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: Column(
          children: [
            _buildProductionProfileHeader(context, userName),
            Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Availability: ${staffAvailability(profileState.value)}'),
                  TextButton.icon(
                    onPressed: profileState.isLoading ? null : () => refreshStaffProfile(context, ref),
                    icon: const Icon(Icons.refresh),
                    label: const Text('Refresh profile'),
                  ),
                  _buildSectionLabel(context, "Management Overview"),
                  const SizedBox(height: 20),
                  Consumer(
                    builder: (context, ref, _) {
                      final jobsAsync = ref.watch(jobsProvider(null));
                      final techsAsync = ref.watch(liveTechniciansProvider);

                      final jobs = jobsAsync.value ?? [];
                      final techs = techsAsync.value ?? [];

                      final active = jobs.where((j) =>
                        j.status == JobStatus.working ||
                        j.status == JobStatus.started ||
                        j.status == JobStatus.travelling ||
                        j.status == JobStatus.arrived ||
                        j.status == JobStatus.assigned
                      ).length;

                      final pending = jobs.where((j) =>
                        j.status == JobStatus.completionRequested ||
                        j.status == JobStatus.workUploaded ||
                        j.status == JobStatus.approvedByManager ||
                        j.status == JobStatus.paymentPending
                      ).length;

                      final completed = jobs.where((j) =>
                        j.status == JobStatus.completed ||
                        j.status == JobStatus.paymentDone
                      ).length;

                      return Column(
                        children: [
                          Row(
                            children: [
                              Expanded(child: _buildMetricTile(context, active.toString(), "Active Jobs", Icons.bolt_rounded, const Color(0xFFEA580C))),
                              const SizedBox(width: 16),
                              Expanded(child: _buildMetricTile(context, pending.toString(), "Pending Review", Icons.hourglass_empty_rounded, const Color(0xFF8B5CF6))),
                            ],
                          ),
                          const SizedBox(height: 16),
                          Row(
                            children: [
                              Expanded(child: _buildMetricTile(context, completed.toString(), "Completed", Icons.check_circle_rounded, const Color(0xFF10B981))),
                              const SizedBox(width: 16),
                              Expanded(child: _buildMetricTile(context, techs.length.toString(), "Team Size", Icons.group_rounded, const Color(0xFF2563EB))),
                            ],
                          ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 32),
                  _buildSectionLabel(context, "Preferences & Configuration"),
                  const SizedBox(height: 16),
                  _buildMenuAction(
                    Icons.account_circle_outlined,
                    "Admin Details",
                    "Manage manager profile and roles",
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (context) => const AccountDetailsScreen()),
                    ),
                  ),
                  _buildMenuAction(Icons.lock_outline_rounded, 'Privacy & Security', 'Account approval and KYC status',
                    onTap: () => showStaffSecurity(context, ref)),
                  _buildMenuAction(Icons.notifications_active_outlined, 'Notification Center', 'View alerts and incoming job requests',
                    onTap: () => NotificationsScreen.open(context)),
                  _buildMenuAction(Icons.support_agent_rounded, 'Technical Support', 'Call or WhatsApp TechBes Admin Support',
                    onTap: () => showStaffSupport(context)),
                  _buildMenuAction(Icons.settings_outlined, 'System Settings', 'Open device settings for TechBes',
                    onTap: () => openStaffAppSettings(context)),
                  const SizedBox(height: 48),
                  CustomButton(
                    label: "SIGN OUT",
                    onPressed: () {
                      ref.read(authProvider.notifier).logout();
                      Navigator.pushAndRemoveUntil(
                        context,
                        MaterialPageRoute(builder: (context) => const LoginScreen()),
                        (route) => false,
                      );
                    },
                    color: const Color(0xFFF43F5E),
                    icon: Icons.power_settings_new_rounded,
                  ),
                  const SizedBox(height: 12),
                  const Center(
                    child: Text(
                      "App Version v2.4.0 (Manager Portal)",
                      style: TextStyle(color: Color(0xFF94A3B8), fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                  ),
                  const SizedBox(height: 40),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProductionProfileHeader(BuildContext context, String userName) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(24, 80, 24, 60),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(44)),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 30, offset: const Offset(0, 15)),
        ],
      ),
      child: Column(
        children: [
          Stack(
            children: [
              const TechbesLogo(size: 112),
              Positioned(
                bottom: 8,
                right: 8,
                child: Container(
                  padding: const EdgeInsets.all(6),
                  decoration: const BoxDecoration(color: Color(0xFF1E3A8A), shape: BoxShape.circle),
                  child: const Icon(Icons.verified_user_rounded, color: Colors.white, size: 16),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          Text(
            userName,
            style: const TextStyle(color: Color(0xFF0F172A), fontSize: 28, fontWeight: FontWeight.w900, letterSpacing: -0.5),
          ),
          const SizedBox(height: 4),
          const Text(
            "OPERATIONS MANAGER",
            style: TextStyle(color: Color(0xFF64748B), fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 1.5),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionLabel(BuildContext context, String text) {
    return Text(
      text.toUpperCase(),
      style: Theme.of(context).textTheme.labelLarge,
    );
  }

  Widget _buildMetricTile(BuildContext context, String value, String label, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.02), blurRadius: 15, offset: const Offset(0, 6))],
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: color.withValues(alpha: 0.1), shape: BoxShape.circle),
            child: Icon(icon, color: color, size: 24),
          ),
          const SizedBox(height: 16),
          Text(value, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: Color(0xFF0F172A))),
          Text(label, style: const TextStyle(color: Color(0xFF64748B), fontSize: 12, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }

  Widget _buildMenuAction(IconData icon, String title, String subtitle, {VoidCallback? onTap}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(24),
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: const Color(0xFFF1F5F9)),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: const Color(0xFFF8FAFC), borderRadius: BorderRadius.circular(16)),
                  child: Icon(icon, color: const Color(0xFF475569), size: 22),
                ),
                const SizedBox(width: 20),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Color(0xFF1E293B))),
                      const SizedBox(height: 2),
                      Text(subtitle, style: const TextStyle(fontSize: 12, color: Color(0xFF94A3B8), fontWeight: FontWeight.w600)),
                    ],
                  ),
                ),
                const Icon(Icons.arrow_forward_ios_rounded, color: Color(0xFFCBD5E1), size: 14),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
