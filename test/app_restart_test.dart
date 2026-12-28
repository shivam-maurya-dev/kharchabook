import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kharchabook/core/app_restart_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel(AppRestartService.channelName);
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('restartApp calls the native restartApp method', () async {
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return true;
    });
    expect(await AppRestartService.restartApp(), isTrue);
    expect(calls, hasLength(1));
    expect(calls.single.method, AppRestartService.methodName);
    expect(AppRestartService.channelName, 'kharchabook/app_restart');
    expect(AppRestartService.methodName, 'restartApp');
  });

  test('native refusal returns false so caller can fall back', () async {
    messenger.setMockMethodCallHandler(channel, (call) async => false);
    expect(await AppRestartService.restartApp(), isFalse);
  });

  test('missing native handler returns false, never throws', () async {
    messenger.setMockMethodCallHandler(channel, null);
    expect(await AppRestartService.restartApp(), isFalse);
  });

  test('platform error returns false, never throws', () async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      throw PlatformException(code: 'NO_LAUNCH_INTENT');
    });
    expect(await AppRestartService.restartApp(), isFalse);
  });
}
