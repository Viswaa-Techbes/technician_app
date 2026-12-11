import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'job_request_screen.dart';
import 'providers/incoming_requests_provider.dart';
import 'services/api_service.dart';

final _notificationsProvider = FutureProvider.autoDispose((ref) {
  return ref.watch(apiServiceProvider).getNotifications();
});

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  static void open(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const NotificationsScreen()),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifications = ref.watch(_notificationsProvider);
    final incoming = ref.watch(incomingRequestsProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          IconButton(
            tooltip: 'Refresh notifications',
            onPressed: notifications.isLoading
                ? null
                : () => ref.invalidate(_notificationsProvider),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (incoming.isNotEmpty)
            Card(
              child: ListTile(
                leading: const Icon(Icons.assignment_outlined),
                title: Text('Incoming job requests (${incoming.length})'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const JobRequestScreen(),
                  ),
                ),
              ),
            ),
          ...notifications.when(
            loading: () => [const Center(child: CircularProgressIndicator())],
            error: (_, _) => [
              const ListTile(
                leading: Icon(Icons.error_outline),
                title: Text(
                  'Could not load notifications. Tap Refresh to retry.',
                ),
              ),
            ],
            data: (items) => items.isEmpty
                ? [
                    ListTile(
                      leading: const Icon(Icons.notifications_none),
                      title: Text(
                        incoming.isEmpty
                            ? 'No notifications yet.'
                            : 'No other notifications.',
                      ),
                    ),
                  ]
                : items.map((item) {
                    final created = DateTime.tryParse(
                      item['createdAt']?.toString() ?? '',
                    );
                    return ListTile(
                      leading: Icon(
                        item['isRead'] == true
                            ? Icons.notifications_none
                            : Icons.notifications_active_outlined,
                      ),
                      title: Text(item['title']?.toString() ?? 'Notification'),
                      subtitle: Text(
                        [
                          if (item['message'] case final String message)
                            message,
                          if (created != null)
                            MaterialLocalizations.of(
                              context,
                            ).formatShortDate(created.toLocal()),
                        ].join('\n'),
                      ),
                    );
                  }).toList(),
          ),
        ],
      ),
    );
  }
}
