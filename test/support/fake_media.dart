import 'package:planner/core/platform/user_media.dart';

class FakeUserMedia implements UserMediaGateway {
  String? nextImage;
  String? nextAudio;
  final deleted = <String>[];

  @override
  Future<String?> pickImage(String name) async => nextImage;
  @override
  Future<String?> pickAudio(String name) async => nextAudio;
  @override
  Future<String?> saveBytes(
    String name,
    List<int> bytes, {
    String? ext,
  }) async => '/fake/$name.${ext ?? 'jpg'}';
  @override
  Future<void> delete(String? path) async {
    if (path != null) deleted.add(path);
  }
}
