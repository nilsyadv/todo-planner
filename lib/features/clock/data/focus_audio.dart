import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

/// Plays the looping focus music. A seam: tests use a fake.
abstract interface class FocusAudio {
  /// Plays [asset] (relative to `assets/`) on a loop, replacing what plays.
  Future<void> play(String asset);

  /// Plays a song picked by the person, on a loop.
  Future<void> playFile(String path);

  Future<void> pause();
  Future<void> resume();
  Future<void> stop();
  Future<void> dispose();
}

class AudioPlayersFocusAudio implements FocusAudio {
  AudioPlayer? _player;

  AudioPlayer get _p => _player ??= AudioPlayer()
    ..setReleaseMode(ReleaseMode.loop)
    ..setVolume(0.7);

  @override
  Future<void> play(String asset) async {
    try {
      await _p.stop();
      await _p.play(AssetSource(asset));
    } catch (e) {
      debugPrint('Focus music failed: $e');
    }
  }

  @override
  Future<void> playFile(String path) async {
    try {
      await _p.stop();
      await _p.play(DeviceFileSource(path));
    } catch (e) {
      debugPrint('Focus music failed: $e');
    }
  }

  @override
  Future<void> pause() async {
    try {
      await _p.pause();
    } catch (_) {}
  }

  @override
  Future<void> resume() async {
    try {
      await _p.resume();
    } catch (_) {}
  }

  @override
  Future<void> stop() async {
    try {
      await _player?.stop();
    } catch (_) {}
  }

  @override
  Future<void> dispose() async {
    try {
      await _player?.dispose();
    } catch (_) {}
    _player = null;
  }
}
