import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:material_ui/material_ui.dart';

import 'popup.dart';

/// Asks before something is removed for good. True when confirmed. What can
/// be brought back with Undo is deleted without a question instead (see
/// `showUndoPopup`).
Future<bool> confirmDelete(
  BuildContext context, {
  required String title,
  required String message,
}) => askPopup(
  context,
  icon: CupertinoIcons.trash,
  title: title,
  message: message,
  confirm: 'Delete',
  danger: true,
);
