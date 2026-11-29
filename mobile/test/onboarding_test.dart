import 'package:devpulse/api/api_client.dart';
import 'package:devpulse/api/health_api.dart';
import 'package:devpulse/auth/auth_service.dart';
import 'package:devpulse/auth/session_store.dart';
import 'package:devpulse/main.dart';
import 'package:devpulse/screens/onboarding_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_backend.dart';

Widget _app(FakeBackend backend) {
  final api = ApiClient(baseUrl: 'http://test', client: backend.client);
  return DevPulseApp(
    auth: AuthService(api: api, store: MemorySessionStore(), browserAuth: (url, scheme) async => ''),
    healthApi: HealthApi(baseUrl: 'http://test', client: backend.client),
  );
}

void main() {
  testWidgets('ilk açılışta tanıtım: üç sayfa, Başla ile giriş ekranı; bir daha gösterilmez', (tester) async {
    SharedPreferences.setMockInitialValues({}); // ilk açılış: tanıtım görülmedi
    await tester.pumpWidget(_app(FakeBackend()));
    await tester.pumpAndSettle();

    expect(find.text('GitHub nabzın'), findsOneWidget);
    await tester.tap(find.text('İleri'));
    await tester.pumpAndSettle();
    expect(find.text('Neyi ölçer, neyi ölçmez'), findsOneWidget);
    expect(find.textContaining('Ölçmez: üretkenlik'), findsOneWidget);
    await tester.tap(find.text('İleri'));
    await tester.pumpAndSettle();
    expect(find.text('Verin nerede'), findsOneWidget);
    expect(find.textContaining('read:user'), findsOneWidget);

    await tester.tap(find.text('Başla'));
    await tester.pumpAndSettle();
    expect(find.text('GitHub ile giriş yap'), findsOneWidget); // giriş ekranı
    expect((await SharedPreferences.getInstance()).getBool(OnboardingStore.prefKey), isTrue);
  });

  testWidgets('tanıtım görülmüşse doğrudan giriş ekranı', (tester) async {
    SharedPreferences.setMockInitialValues({OnboardingStore.prefKey: true});
    await tester.pumpWidget(_app(FakeBackend()));
    await tester.pumpAndSettle();
    expect(find.text('GitHub nabzın'), findsNothing);
    expect(find.text('GitHub ile giriş yap'), findsOneWidget);
  });

  testWidgets('Geç ile tanıtım atlanır', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(_app(FakeBackend()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Geç'));
    await tester.pumpAndSettle();
    expect(find.text('GitHub ile giriş yap'), findsOneWidget);
  });
}
