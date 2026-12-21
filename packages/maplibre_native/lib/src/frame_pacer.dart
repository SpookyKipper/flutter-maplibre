import 'dart:async';

import 'package:flutter/foundation.dart';

/// Holds the frame demands of a map back to about as many frames as the
/// display shows.
///
/// A demand renders as soon as the map changes, so during an animation a
/// renderer that demands the next frame right after the last one renders as
/// fast as the GPU can, far more frames than the display shows, and Flutter
/// shows only the newest. The renderer asks [ready] before each demand, and
/// tells [sent] when the demand goes out and [rendered] when its frame
/// rendered; for a demand that comes too early, the pacer demands again
/// once it may.
///
/// Two limits hold a demand back: at most [frameRate] frames per second,
/// timed by a [Timer], and, where the renderer passes `onDisplayFrame` (on
/// web, the browser's animation frames), one frame per display refresh.
final class FramePacer {
  /// Creates a pacer that calls `demand` once a held back demand may go out.
  /// `onDisplayFrame` registers a callback for the next display refresh.
  /// Tests can replace the `clock` and the `timer`.
  FramePacer(
    void Function() demand, {
    this._onDisplayFrame,
    @visibleForTesting Duration Function()? clock,
    @visibleForTesting
    Timer Function(Duration duration, void Function() callback)? timer,
  }) : _demand = demand,
       _clock = clock ?? _stopwatch(),
       _timer = timer ?? Timer.new;

  static Duration Function() _stopwatch() {
    final stopwatch = Stopwatch()..start();
    return () => stopwatch.elapsed;
  }

  final void Function() _demand;
  final void Function(void Function() callback)? _onDisplayFrame;
  final Duration Function() _clock;
  final Timer Function(Duration duration, void Function() callback) _timer;

  /// When the last frame counts as started.
  Duration? _lastFrame;

  /// When the last demand went out, see [sent].
  Duration? _sent;

  /// The timer of a demand held back by [frameRate].
  Timer? _held;

  /// Whether a frame rendered since the last display refresh.
  var _awaitingDisplayFrame = false;

  /// Whether a demand waits for the next display refresh.
  var _heldForDisplay = false;

  var _disposed = false;

  /// The most frames per second, such as the refresh rate of the display or
  /// a lower cap of the app, or null for no limit but the display refreshes
  /// of `onDisplayFrame`. Defaults to 60.
  double? get frameRate => _frameRate;
  double? _frameRate = 60;
  set frameRate(double? rate) {
    assert(
      rate == null || (rate > 0 && rate.isFinite),
      'frameRate must be finite and > 0',
    );
    if (rate == _frameRate) return;
    _frameRate = rate;
    // A held back demand goes out at the new rate.
    if (_held != null) {
      _held!.cancel();
      _held = null;
      _demand();
    }
  }

  /// The shortest time between the starts of two frames: a little less than
  /// one frame at [frameRate], so that timer jitter doesn't push every frame
  /// past a display refresh and halve the frame rate.
  Duration get interval => switch (_frameRate) {
    final rate? => Duration(
      microseconds: (0.9 * Duration.microsecondsPerSecond / rate).round(),
    ),
    null => Duration.zero,
  };

  /// Whether a demand may go out now. If not, the pacer demands again once
  /// it may.
  bool ready() {
    if (_held != null || _heldForDisplay) return false;
    if (_awaitingDisplayFrame) {
      _heldForDisplay = true;
      return false;
    }
    final last = _lastFrame;
    if (last == null) return true;
    final wait = interval - (_clock() - last);
    if (wait <= Duration.zero) return true;
    // Timers count whole milliseconds and would fire up to one early, which
    // would take a second timer to reach the interval.
    _held = _timer(
      Duration(milliseconds: (wait.inMicroseconds / 1000).ceil()),
      () {
        _held = null;
        _demand();
      },
    );
    return false;
  }

  /// Records that a demand went out now.
  void sent() => _sent = _clock();

  /// Records that the map rendered the frame of the last demand.
  ///
  /// A frame that rendered within an interval of its demand, as each frame
  /// of an animation does, counts from its demand, so that the time it took
  /// to render doesn't lower the frame rate. One that took up to two
  /// intervals, as on a GPU too slow for the frame rate, may be followed at
  /// once. A demand that waited longer for the map to change counts from
  /// now.
  void rendered() {
    final now = _clock();
    final sent = _sent ?? now;
    final interval = this.interval;
    final took = now - sent;
    _lastFrame = took < interval
        ? sent
        : took < interval * 2
        ? now - interval
        : now;
    final onDisplayFrame = _onDisplayFrame;
    if (onDisplayFrame != null && !_awaitingDisplayFrame) {
      _awaitingDisplayFrame = true;
      onDisplayFrame(() {
        _awaitingDisplayFrame = false;
        if (_heldForDisplay && !_disposed) {
          _heldForDisplay = false;
          _demand();
        }
      });
    }
  }

  /// Drops a held back demand.
  void dispose() {
    _disposed = true;
    _held?.cancel();
    _held = null;
    _heldForDisplay = false;
  }
}
