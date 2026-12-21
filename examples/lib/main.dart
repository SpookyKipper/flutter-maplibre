import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:maplibre/maplibre.dart';
import 'package:maplibre_debug/maplibre_debug.dart';
import 'package:maplibre_example/app/router.dart';
import 'package:maplibre_example/app/theme.dart';
import 'package:maplibre_example/example/sources/source_type_page.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    final license = await rootBundle.loadString('assets/fonts/OFL.txt');
    yield LicenseEntryWithLineBreaks(const ['Alata'], license);
  });
  addTileGridSourceType();
  MapLibreRegistry.addPlugin(const DebugOverlaysPlugin());
  runApp(const ExampleApp());
}

class ExampleApp extends StatelessWidget {
  const ExampleApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp.router(
    title: 'MapLibre for Flutter',
    debugShowCheckedModeBanner: false,
    theme: exampleTheme(Brightness.light),
    darkTheme: exampleTheme(Brightness.dark),
    routerConfig: router,
  );
}
