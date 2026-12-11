import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

Future<void> showStaffSupport(BuildContext context) => showDialog<void>(
  context: context,
  builder: (context) => AlertDialog(
    title: const Text('TechBes Admin Support'),
    content: const Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Contact Admin Support for help with your staff account.'),
        SizedBox(height: 12),
        Text('+91 95911 44949'),
        StaffSupportActions(),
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

class StaffSupportActions extends StatelessWidget {
  const StaffSupportActions({super.key});

  Future<void> _open(BuildContext context, Uri uri) async {
    try {
      if (await launchUrl(uri, mode: LaunchMode.externalApplication)) return;
    } catch (_) {
      // The device may have no app registered for this link.
    }
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not open the link. Contact +91 95911 44949.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    children: [
      TextButton.icon(
        onPressed: () =>
            _open(context, Uri(scheme: 'tel', path: '+919591144949')),
        icon: const Icon(Icons.call_outlined),
        label: const Text('Call'),
      ),
      TextButton.icon(
        onPressed: () => _open(context, Uri.https('wa.me', '/919591144949')),
        icon: const Icon(Icons.chat_outlined),
        label: const Text('WhatsApp'),
      ),
    ],
  );
}
