import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:si_learning/core/branding/app_brand.dart';
import 'package:si_learning/features/auth/presentation/screens/startup_splash_screen.dart';

const _destinationKey = ValueKey('splash-test-destination');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('team splash artwork is bundled', () async {
    expect(
      (await rootBundle.load(AppBrand.splashTeamAsset)).lengthInBytes,
      greaterThan(0),
    );
  });

  for (final scenario in [
    (size: const Size(1280, 900), mobile: false, scale: 1.0),
    (size: const Size(430, 900), mobile: true, scale: 1.0),
    (size: const Size(320, 640), mobile: true, scale: 1.6),
    (size: const Size(740, 360), mobile: false, scale: 1.6),
  ]) {
    testWidgets(
      'keeps artwork and entry usable at ${scenario.size}, scale ${scenario.scale}',
      (tester) async {
        _setView(tester, scenario.size);
        await tester.pumpWidget(_app(textScale: scenario.scale));
        await tester.pump();

        final image = tester.widget<Image>(
          _key(scenario.mobile ? 'splash-mobile-art' : 'splash-desktop-art'),
        );
        expect(image.fit, BoxFit.contain);
        expect(image.image, isA<AssetImage>());
        expect((image.image as AssetImage).assetName, AppBrand.splashTeamAsset);
        final semantics = tester.ensureSemantics();
        try {
          await tester.pump();
          expect(
            find.bySemanticsLabel(
              'Ilustrasi lima anggota tim SIPAPIN belajar bersama.',
            ),
            findsOneWidget,
          );
        } finally {
          semantics.dispose();
        }
        expect(find.byType(CircularProgressIndicator), findsOneWidget);
        expect(find.byType(TextButton), findsNothing);
        expect(find.byType(FilledButton), findsNothing);
        await tester.pump(const Duration(seconds: 4));
        await tester.pump(const Duration(milliseconds: 250));
        expect(_key('splash-test-destination'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('automatically opens the destination after four seconds', (
    tester,
  ) async {
    await tester.pumpWidget(_app());
    await tester.pump(const Duration(milliseconds: 3999));
    expect(_key('startup-intro'), findsOneWidget);
    expect(_key('splash-test-destination'), findsNothing);

    await tester.pump(const Duration(milliseconds: 1));
    await tester.pumpAndSettle();
    expect(_key('startup-intro'), findsNothing);
    expect(_key('splash-test-destination'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('reduced motion preserves loading indicator and auto entry', (
    tester,
  ) async {
    await tester.pumpWidget(_app(disableAnimations: true));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    final switcher = tester.widget<AnimatedSwitcher>(
      find.byType(AnimatedSwitcher).first,
    );
    expect(switcher.duration, Duration.zero);

    await tester.pump(const Duration(milliseconds: 3999));
    expect(_key('splash-test-destination'), findsNothing);
    await tester.pump(const Duration(milliseconds: 1));
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pumpAndSettle();
    expect(_key('splash-test-destination'), findsOneWidget);
    expect(_key('startup-intro'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('destination mounts once and survives the outgoing intro fade', (
    tester,
  ) async {
    var mounts = 0;
    var disposals = 0;
    await tester.pumpWidget(
      _app(
        destination: _LifecycleDestination(
          onMount: () => mounts++,
          onDispose: () => disposals++,
        ),
      ),
    );
    expect(mounts, 0);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 4100));
    await tester.pump();
    expect(mounts, 1);
    expect(disposals, 0);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 10));
    expect(mounts, 1);
    expect(disposals, 0);
    expect(_key('splash-test-destination'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    expect(disposals, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('unmounting the intro cancels its pending automatic entry', (
    tester,
  ) async {
    await tester.pumpWidget(_app());
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 6));
    expect(tester.takeException(), isNull);
  });
}

Finder _key(String value) => find.byKey(ValueKey(value));

void _setView(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Widget _app({
  double textScale = 1,
  bool disableAnimations = false,
  Widget? destination,
}) => MaterialApp(
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(
      textScaler: TextScaler.linear(textScale),
      disableAnimations: disableAnimations,
    ),
    child: child!,
  ),
  home: StartupSplashScreen(
    autoAdvanceAfter: const Duration(seconds: 4),
    destination:
        destination ??
        const Scaffold(
          key: _destinationKey,
          body: Center(child: Text('Halaman tujuan')),
        ),
  ),
);

class _LifecycleDestination extends StatefulWidget {
  const _LifecycleDestination({required this.onMount, required this.onDispose});

  final VoidCallback onMount;
  final VoidCallback onDispose;

  @override
  State<_LifecycleDestination> createState() => _LifecycleDestinationState();
}

class _LifecycleDestinationState extends State<_LifecycleDestination> {
  @override
  void initState() {
    super.initState();
    widget.onMount();
  }

  @override
  void dispose() {
    widget.onDispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const Scaffold(
    key: _destinationKey,
    body: Center(child: Text('Halaman tujuan')),
  );
}
