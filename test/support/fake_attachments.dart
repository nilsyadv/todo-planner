import 'package:planner/features/attachments/domain/attachment.dart';

class FakeAttachmentFiles implements AttachmentFiles {
  PickedAttachment? next;
  AttachmentException? error;
  final picked = <bool>[]; // image: true / file: false
  final deleted = <String>[];
  final copies = <String>[];

  @override
  Future<PickedAttachment?> pick({required bool image}) async {
    picked.add(image);
    final e = error;
    if (e != null) throw e;
    return next;
  }

  @override
  Future<void> delete(String path) async => deleted.add(path);

  @override
  Future<bool> saveCopy(String path, String name) async {
    copies.add(name);
    return true;
  }
}
