import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:savesta_clone/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');
  const sharedPrefsChannel = MethodChannel('plugins.flutter.io/shared_preferences');
  const shareMethodChannel = MethodChannel('savesta_clone/share');
  const shareEventsChannel = MethodChannel('savesta_clone/share_events');

  setUp(() {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(pathProviderChannel, (call) async {
      return '/tmp/savesta_clone_test_docs';
    });
    messenger.setMockMethodCallHandler(sharedPrefsChannel, (call) async {
      if (call.method == 'getAll') return <String, dynamic>{};
      return null;
    });
    messenger.setMockMethodCallHandler(shareMethodChannel, (call) async {
      return null; // no shared text on cold start
    });
    messenger.setMockMethodCallHandler(shareEventsChannel, (call) async {
      return null; // listen/cancel -> stream never emits
    });
  });

  tearDown(() {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(pathProviderChannel, null);
    messenger.setMockMethodCallHandler(sharedPrefsChannel, null);
    messenger.setMockMethodCallHandler(shareMethodChannel, null);
    messenger.setMockMethodCallHandler(shareEventsChannel, null);
  });

  testWidgets('app boots to the Save screen', (tester) async {
    await tester.pumpWidget(const SavestaCloneApp());
    await tester.pumpAndSettle();

    expect(find.text('Savesta Clone'), findsOneWidget);
    expect(find.text('Fetch media'), findsOneWidget);
    expect(find.text('Save'), findsOneWidget); // bottom nav label
    expect(find.text('Downloads'), findsWidgets);
  });
}
