import 'dart:async';

import 'package:flutter/widgets.dart';

/// Plays the scenes of one or more showcases in turn, and pauses while the
/// user interacts.
///
/// [holds] has, per showcase, how long each of its scenes shows. After the
/// last scene of a showcase the player goes on with the first scene of the
/// next one, and after the last showcase with the first again.
class ScenePlayer extends ChangeNotifier {
  ScenePlayer({
    required this.holds,
    this.idle = const Duration(seconds: 15),
    int showcase = 0,
  }) : assert(
         holds.isNotEmpty && holds.every((s) => s.isNotEmpty),
         'Every showcase needs a scene.',
       ),
       _showcase = showcase.clamp(0, holds.length - 1);

  /// How long each scene shows, per showcase.
  final List<List<Duration>> holds;

  /// How long the player waits after the last interaction before it plays
  /// on.
  final Duration idle;

  Timer? _timer;

  /// The index of the showcase in [holds] that plays.
  int get showcase => _showcase;
  int _showcase;

  /// The index of the scene in the showcase that plays.
  int get scene => _scene;
  int _scene = 0;

  /// Counts the scenes shown, so that showing the same scene again, e.g.
  /// after the user moved the map, still counts as a change.
  int get revision => _revision;
  int _revision = 0;

  /// Whether the player moves on to the next scene by itself.
  bool get playing => _playing;
  bool _playing = false;

  /// Whether the player waits for the user to stop interacting.
  bool get paused => _paused;
  bool _paused = false;

  /// Starts to move on from the current scene by itself.
  void play() {
    _playing = true;
    _paused = false;
    _schedule(_holdOfScene);
    notifyListeners();
  }

  /// Stops moving on by itself.
  void stop() {
    _timer?.cancel();
    _playing = false;
    _paused = false;
    notifyListeners();
  }

  /// Reports a user interaction, e.g. a touch on the map. A playing player
  /// pauses and plays on with the next scene once the user did nothing for
  /// [idle].
  void interact() {
    if (!_playing) return;
    final notify = !_paused;
    _paused = true;
    _schedule(idle);
    if (notify) notifyListeners();
  }

  /// Shows [scene] of the current showcase, e.g. one the user picked.
  void select(int scene) {
    _scene = scene.clamp(0, holds[_showcase].length - 1);
    _revision++;
    if (_playing) {
      _paused = false;
      _schedule(_holdOfScene);
    }
    notifyListeners();
  }

  /// Moves on to the next scene.
  void next() {
    _paused = false;
    if (_scene + 1 < holds[_showcase].length) {
      _scene++;
    } else {
      _scene = 0;
      _showcase = (_showcase + 1) % holds.length;
    }
    _revision++;
    if (_playing) _schedule(_holdOfScene);
    notifyListeners();
  }

  /// Goes back to the previous scene, and from the first scene of a
  /// showcase to the last scene of the showcase before it.
  void previous() {
    _paused = false;
    if (_scene > 0) {
      _scene--;
    } else {
      _showcase = (_showcase - 1) % holds.length;
      _scene = holds[_showcase].length - 1;
    }
    _revision++;
    if (_playing) _schedule(_holdOfScene);
    notifyListeners();
  }

  Duration get _holdOfScene => holds[_showcase][_scene];

  void _schedule(Duration delay) {
    _timer?.cancel();
    _timer = Timer(delay, next);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}

/// Reports every pointer and key input to [player], so that the tour waits
/// while the user drags, pinches or scrolls, not only when a touch starts.
///
/// A gesture on the map also stops a running camera flight.
class SceneInputListener extends StatelessWidget {
  const SceneInputListener({
    required this.player,
    required this.child,
    this.autofocus = false,
    super.key,
  });

  final ScenePlayer player;
  final Widget child;

  /// Whether to take the keyboard focus, so that keys count as input before
  /// anything else has the focus.
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    void interact(Object? _) => player.interact();
    return Focus(
      autofocus: autofocus,
      onKeyEvent: (node, event) {
        player.interact();
        return KeyEventResult.ignored;
      },
      child: Listener(
        onPointerDown: interact,
        onPointerMove: interact,
        onPointerSignal: interact,
        onPointerPanZoomStart: interact,
        onPointerPanZoomUpdate: interact,
        child: child,
      ),
    );
  }
}
