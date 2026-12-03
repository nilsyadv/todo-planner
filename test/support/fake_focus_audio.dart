import 'package:planner/features/clock/data/focus_audio.dart';
import 'package:planner/features/clock/data/focus_song_store.dart';

class MemoryFocusSongStore implements FocusSongStore {
  final songs = <String, String>{};
  @override
  Future<String?> load(String mode) async => songs[mode];
  @override
  Future<void> save(String mode, String? path) async {
    if (path == null) {
      songs.remove(mode);
    } else {
      songs[mode] = path;
    }
  }
}

class FakeFocusAudio implements FocusAudio {
  final log = <String>[];

  @override
  Future<void> play(String asset) async => log.add('play $asset');
  @override
  Future<void> playFile(String path) async => log.add('file $path');
  @override
  Future<void> pause() async => log.add('pause');
  @override
  Future<void> resume() async => log.add('resume');
  @override
  Future<void> stop() async => log.add('stop');
  @override
  Future<void> dispose() async => log.add('dispose');
}
