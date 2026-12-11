import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

import '../features/auth/presentation/providers/auth_provider.dart';
import '../services/api_service.dart';

final staffProfileProvider = FutureProvider.autoDispose((ref) {
  return ref
      .watch(apiServiceProvider)
      .getCurrentUserProfile()
      .timeout(const Duration(seconds: 20));
});

Future<void> refreshStaffProfile(BuildContext context, WidgetRef ref) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    ref.invalidate(staffProfileProvider);
    await ref.read(staffProfileProvider.future);
    if (context.mounted) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Profile and availability refreshed.')),
      );
    }
  } catch (_) {
    if (context.mounted) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Could not refresh your profile. Please retry.'),
        ),
      );
    }
  }
}

String staffAvailability(Map<String, dynamic>? profile) =>
    switch (profile?['isOnline']) {
      true => 'Online',
      false => 'Offline',
      _ => 'Unavailable',
    };

Future<void> showStaffSecurity(BuildContext context, WidgetRef ref) {
  final staff = ref.read(authProvider);
  final profile = ref.read(staffProfileProvider).value;
  final approval = profile?['isApproved'] ?? staff?.isApproved;
  return showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Privacy & Security'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            "Staff email: ${profile?['email'] ?? staff?.email ?? 'Unavailable'}",
          ),
          const SizedBox(height: 8),
          Text(
            "Account approval: ${approval == true
                ? 'Approved'
                : approval == false
                ? 'Pending approval'
                : 'Unavailable'}",
          ),
          Text(
            "KYC verification: ${profile?['kycStatus'] ?? staff?.kycStatus ?? 'Unavailable'}",
          ),
          const SizedBox(height: 12),
          const Text(
            'Contact TechBes Admin Support for changes to your account or security settings.',
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
      ],
    ),
  );
}

Future<void> openStaffAppSettings(BuildContext context) async {
  try {
    if (await Geolocator.openAppSettings()) return;
  } catch (_) {
    // Settings may be unavailable on the current platform.
  }
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Open TechBes in your device’s app settings.'),
      ),
    );
  }
}
