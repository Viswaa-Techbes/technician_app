import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:technician_app/login_screen.dart';
import 'package:technician_app/notifications_screen.dart';
import 'package:technician_app/services/api_service.dart';
import 'package:technician_app/widgets/staff_profile_actions.dart';

class _StaffApi extends ApiService {
  _StaffApi() : super(null);

  var notificationReads = 0;
  var profileReads = 0;

  @override
  Future<List<Map<String, dynamic>>> getNotifications() async {
    if (++notificationReads == 1) return [];
    return [
      {'title': 'Work order assigned', 'message': 'Open your jobs list.'},
    ];
  }

  @override
  Future<Map<String, dynamic>> getCurrentUserProfile() async => {
    'isOnline': ++profileReads > 1,
  };
}

void main() {
  testWidgets('Forgot Password opens staff recovery and validates email', (
    tester,
  ) async {
    await tester.pumpWidget(
      const ProviderScope(child: MaterialApp(home: LoginScreen())),
    );
    final forgotPassword = find.text('Forgot Password?');
    await tester.ensureVisible(forgotPassword);
    await tester.tap(forgotPassword);
    await tester.pumpAndSettle();

    expect(find.text('Reset staff password'), findsOneWidget);
    expect(find.text('Call'), findsOneWidget);
    expect(find.text('WhatsApp'), findsOneWidget);

    await tester.tap(find.text('Send reset link'));
    await tester.pumpAndSettle();
    expect(find.text('Enter a valid email address.'), findsOneWidget);
  });

  testWidgets('Notifications show empty state and refresh from the API', (
    tester,
  ) async {
    final api = _StaffApi();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [apiServiceProvider.overrideWithValue(api)],
        child: const MaterialApp(home: NotificationsScreen()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('No notifications yet.'), findsOneWidget);

    await tester.tap(find.byTooltip('Refresh notifications'));
    await tester.pumpAndSettle();
    expect(api.notificationReads, 2);
    expect(find.text('Work order assigned'), findsOneWidget);
    expect(find.text('Open your jobs list.'), findsOneWidget);
  });

  testWidgets('Profile refresh updates availability and confirms success', (
    tester,
  ) async {
    final api = _StaffApi();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [apiServiceProvider.overrideWithValue(api)],
        child: MaterialApp(
          home: Scaffold(
            body: Consumer(
              builder: (context, ref, _) => TextButton(
                onPressed: () => refreshStaffProfile(context, ref),
                child: Text(
                  staffAvailability(ref.watch(staffProfileProvider).value),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Offline'));
    await tester.pumpAndSettle();

    expect(api.profileReads, 2);
    expect(find.text('Online'), findsOneWidget);
    expect(find.text('Profile and availability refreshed.'), findsOneWidget);
  });
}
