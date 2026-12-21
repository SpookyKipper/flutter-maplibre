import 'package:integration_test/integration_test.dart';

import 'background_test.dart' as background;
import 'camera_test.dart' as camera;
import 'debugging_test.dart' as debugging;
import 'events_test.dart' as events;
import 'features_test.dart' as features;
import 'gestures_test.dart' as gestures;
import 'layers_test.dart' as layers;
import 'map_test.dart' as map;
import 'memory_test.dart' as memory;
import 'mlt_test.dart' as mlt;
import 'network_test.dart' as network;
import 'offline_test.dart' as offline;
import 'paused_test.dart' as paused;
import 'plugin_test.dart' as plugin;
import 'projection_test.dart' as projection;
import 'source_type_test.dart' as source_type;
import 'style_state_test.dart' as style_state;
import 'style_test.dart' as style;
import 'ui_test.dart' as ui;
import 'unsupported_test.dart' as unsupported;
import 'user_location_test.dart' as user_location;

/// Runs every integration test in one app launch, which is much faster on
/// devices than one launch per file.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  map.runTests();
  camera.runTests();
  events.runTests();
  projection.runTests();
  style.runTests();
  style_state.runTests();
  features.runTests();
  mlt.runTests();
  source_type.runTests();
  plugin.runTests();
  network.runTests();
  layers.runTests();
  gestures.runTests();
  ui.runTests();
  user_location.runTests();
  offline.runTests();
  paused.runTests();
  background.runTests();
  unsupported.runTests();
  debugging.runTests();
  memory.runTests();
}
