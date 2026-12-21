import 'dart:io';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maplibre_example/app/example_menu.dart';
import 'package:maplibre_example/app/example_scaffold.dart';
import 'package:maplibre_example/app/examples.dart';
import 'package:maplibre_example/app/kiosk/scene_player.dart';
import 'package:maplibre_example/app/router.dart';
import 'package:maplibre_example/app/shell.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('catalog', () {
    test('every example has its own path', () {
      final paths = examples.map((example) => example.path).toList();
      expect(paths.toSet(), hasLength(paths.length));
    });

    test('every example links its source file', () {
      for (final example in examples) {
        expect(
          File('lib/example/${example.source}').existsSync(),
          isTrue,
          reason: example.source,
        );
      }
    });

    test('the old paths lead to examples', () {
      final paths = {for (final example in examples) example.path};
      for (final MapEntry(key: old, value: now) in legacyPaths.entries) {
        expect(paths, contains(Uri.parse(now).path), reason: old);
      }
    });

    test('the kiosk shows showcases of the menu', () {
      final paths = {for (final example in examples) example.path};
      for (final showcase in kioskShowcases) {
        expect(paths, contains(examplePathOf(showcase)));
      }
    });
  });

  group('shell', () {
    Future<void> pumpShell(WidgetTester tester, Size size) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        const MaterialApp(
          home: AppShell(
            location: '/',
            child: Column(
              children: [
                PageHeader(title: 'A page'),
                Expanded(child: SizedBox()),
              ],
            ),
          ),
        ),
      );
    }

    // A window can be laid out at width 0, e.g. while Windows minimizes it.
    for (final size in const [Size(0, 600), Size(800, 0), Size.zero]) {
      testWidgets('lays out at $size', (tester) async {
        await pumpShell(tester, size);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('shows the menu beside the page on large screens', (
      tester,
    ) async {
      await pumpShell(tester, const Size(1280, 800));
      expect(find.byType(ExampleMenu), findsOneWidget);
      expect(find.byType(Drawer), findsNothing);
    });

    testWidgets('opens the menu with a button on small screens', (
      tester,
    ) async {
      await pumpShell(tester, const Size(400, 800));
      expect(find.byType(ExampleMenu), findsNothing);
      await tester.tap(find.byTooltip('Menu'));
      await tester.pumpAndSettle();
      expect(find.byType(ExampleMenu), findsOneWidget);
    });
  });

  group('ExampleScaffold', () {
    Future<void> pumpPage(WidgetTester tester, Size size) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        const MaterialApp(
          home: ExampleScaffold(
            body: SizedBox.expand(),
            info: Text('About the page'),
            options: [Text('An option')],
          ),
        ),
      );
    }

    testWidgets('shows the panel beside the page on wide screens', (
      tester,
    ) async {
      await pumpPage(tester, const Size(1400, 800));
      expect(find.text('An option'), findsOneWidget);
    });

    testWidgets('opens the panel with a button on small screens', (
      tester,
    ) async {
      await pumpPage(tester, const Size(400, 800));
      expect(find.text('An option'), findsNothing);
      await tester.tap(find.byIcon(Icons.tune));
      await tester.pumpAndSettle();
      expect(find.text('An option'), findsOneWidget);
    });

    testWidgets('embedded, shows a bar and lets the map be used on a click', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(800, 500);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      var taps = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: AppShell(
            location: '/',
            embedded: true,
            child: ExampleScaffold(
              body: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => taps++,
                child: const SizedBox.expand(),
              ),
              options: const [Text('An option')],
            ),
          ),
        ),
      );
      expect(find.byType(ExampleMenu), findsNothing);
      expect(find.byType(PageHeader), findsNothing);
      expect(find.byIcon(Icons.tune), findsOneWidget);
      expect(find.byIcon(Icons.open_in_new), findsOneWidget);

      // The first click only activates the map.
      await tester.tapAt(const Offset(400, 300));
      await tester.pump();
      expect(taps, 0);
      await tester.tapAt(const Offset(400, 300));
      await tester.pump();
      expect(taps, 1);
    });
  });

  group('ScenePlayer', () {
    const hold = Duration(seconds: 10);
    const idle = Duration(seconds: 5);

    ScenePlayer newPlayer() => ScenePlayer(
      holds: const [
        [hold, hold],
        [hold],
      ],
      idle: idle,
    );

    test('moves on after the hold of each scene', () {
      fakeAsync((async) {
        final player = newPlayer()..play();
        async.elapse(hold);
        expect((player.showcase, player.scene), (0, 1));
        async.elapse(hold);
        expect((player.showcase, player.scene), (1, 0));
        async.elapse(hold);
        expect((player.showcase, player.scene), (0, 0));
        player.dispose();
      });
    });

    test('pauses on interaction and plays on after the idle time', () {
      fakeAsync((async) {
        final player = newPlayer()..play();
        async.elapse(hold - const Duration(seconds: 1));
        player.interact();
        expect(player.paused, isTrue);
        async.elapse(idle - const Duration(seconds: 1));
        player.interact();
        async.elapse(idle - const Duration(seconds: 1));
        expect((player.scene, player.paused), (0, true));
        async.elapse(const Duration(seconds: 1));
        expect((player.scene, player.paused), (1, false));
        player.dispose();
      });
    });

    test('stays on a scene while stopped', () {
      fakeAsync((async) {
        final player = newPlayer()
          ..play()
          ..stop()
          ..interact();
        async.elapse(hold * 3);
        expect((player.scene, player.playing), (0, false));
        player.dispose();
      });
    });

    test('counts picking the same scene again as a change', () {
      final player = newPlayer();
      final revision = player.revision;
      player.select(player.scene);
      expect(player.revision, revision + 1);
      player.dispose();
    });

    test('goes back across showcases', () {
      final player = newPlayer()..previous();
      expect((player.showcase, player.scene), (1, 0));
      player.previous();
      expect((player.showcase, player.scene), (0, 1));
      player.next();
      expect((player.showcase, player.scene), (1, 0));
      player.dispose();
    });
  });
}
