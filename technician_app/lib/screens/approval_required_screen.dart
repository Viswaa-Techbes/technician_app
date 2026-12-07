import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/security/rbac_constants.dart';
import '../features/auth/presentation/providers/auth_provider.dart';
import '../login_screen.dart';
import '../main_screen.dart';
import '../manager_main_screen.dart';
import 'kyc_screen.dart';

class ApprovalRequiredScreen extends ConsumerStatefulWidget {
  final String? mobileNumber;
  final String? password;

  const ApprovalRequiredScreen({
    super.key,
    this.mobileNumber,
    this.password,
  });

  @override
  ConsumerState<ApprovalRequiredScreen> createState() => _ApprovalRequiredScreenState();
}

class _ApprovalRequiredScreenState extends ConsumerState<ApprovalRequiredScreen> {
  bool _checking = false;

  Future<void> _checkStatus() async {
    setState(() => _checking = true);
    try {
      final approved = await ref.read(authProvider.notifier).checkApprovalStatus(
            mobileNumber: widget.mobileNumber,
            password: widget.password,
          );
      if (!mounted) return;
      if (approved) {
        final user = ref.read(authProvider);
        if (user != null) {
          Widget nextScreen;
          if (user.role == Role.manager) {
            nextScreen = const ManagerMainScreen();
          } else if (user.kycStatus != 'Approved') {
            nextScreen = const KycScreen();
          } else {
            nextScreen = const MainScreen();
          }
          Navigator.pushAndRemoveUntil(
            context,
            MaterialPageRoute(builder: (_) => nextScreen),
            (route) => false,
          );
          return;
        }
      }
      final currentKyc = ref.read(authProvider)?.kycStatus.trim().toLowerCase() ?? '';
      if (currentKyc == 'rejected') {
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (_) => const KycScreen()),
          (route) => false,
        );
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Your account is still pending Admin verification.'),
          backgroundColor: Color(0xFFD97706),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Status check failed: $e')),
      );
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  Future<void> _handleLogout() async {
    await ref.read(authProvider.notifier).logout();
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(28.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 92,
                  height: 92,
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF3C7),
                    shape: BoxShape.circle,
                    border: Border.all(color: const Color(0xFFF59E0B), width: 2),
                  ),
                  child: const Icon(
                    Icons.verified_user_outlined,
                    size: 46,
                    color: Color(0xFFD97706),
                  ),
                ),
                const SizedBox(height: 24),
                const Text(
                  'Approval Required',
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF0F172A),
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                const Text(
                  'KYC Submitted! Your account is awaiting Admin verification. You will be able to access jobs and dashboard once approved.',
                  style: TextStyle(
                    fontSize: 15,
                    height: 1.5,
                    color: Color(0xFF475569),
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 32),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton.icon(
                    onPressed: _checking ? null : _checkStatus,
                    icon: _checking
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : const Icon(Icons.refresh_rounded),
                    label: Text(
                      _checking ? 'Checking...' : 'Check Approval Status',
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF1E3A8A),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: OutlinedButton.icon(
                    onPressed: _checking ? null : _handleLogout,
                    icon: const Icon(Icons.logout_rounded),
                    label: const Text(
                      'Logout',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFFDC2626),
                      side: const BorderSide(color: Color(0xFFFCA5A5)),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
