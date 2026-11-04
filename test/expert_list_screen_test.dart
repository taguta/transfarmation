import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:transfarmation/features/expert/domain/entities/expert_entity.dart';
import 'package:transfarmation/features/expert/presentation/providers/expert_providers.dart';
import 'package:transfarmation/features/expert/presentation/screens/expert_list_screen.dart';

Widget _app(List<ExpertEntity> experts) {
  final router = GoRouter(
    routes: [
      GoRoute(path: '/', builder: (_, _) => const ExpertListScreen()),
      GoRoute(path: '/diagnosis', builder: (_, _) => const Scaffold(body: Text('Crop Check page'))),
      GoRoute(path: '/home', builder: (_, _) => const Scaffold(body: Text('Home'))),
    ],
  );
  return ProviderScope(
    overrides: [expertsProvider.overrideWith((ref, _) async => experts)],
    child: MaterialApp.router(routerConfig: router),
  );
}

const _expert = ExpertEntity(
  id: 'e1',
  name: 'Tendai Moyo',
  specialization: 'Crop Diseases',
  rating: 0,
  reviewsCount: 0,
  consultationFee: 10,
  isAvailable: true,
);

void main() {
  testWidgets('points to the real route and does not pretend to be an AI chat', (tester) async {
    await tester.pumpWidget(_app(const []));
    await tester.pumpAndSettle();

    expect(find.text('Crop or animal problem?'), findsOneWidget);
    expect(find.text('No specialists are registered yet.'), findsOneWidget);
    expect(find.textContaining('AI'), findsNothing);
  });

  testWidgets('a specialist with no ratings shows "No ratings yet", not five stars', (tester) async {
    await tester.pumpWidget(_app(const [_expert]));
    await tester.pumpAndSettle();

    expect(find.text('Tendai Moyo'), findsOneWidget);
    expect(find.text('No ratings yet'), findsOneWidget);
  });

  testWidgets('opening a specialist says direct messaging is not available and offers Crop Check', (tester) async {
    await tester.pumpWidget(_app(const [_expert]));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Tendai Moyo'));
    await tester.pumpAndSettle();

    expect(find.textContaining('not available yet'), findsOneWidget);
    await tester.tap(find.text('Start a Crop Check'));
    await tester.pumpAndSettle();
    expect(find.text('Crop Check page'), findsOneWidget);
  });

  testWidgets('the search box filters specialists', (tester) async {
    await tester.pumpWidget(_app(const [_expert]));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pumpAndSettle();
    expect(find.text('No specialists match your search.'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'disease');
    await tester.pumpAndSettle();
    expect(find.text('Tendai Moyo'), findsOneWidget);
  });
}
