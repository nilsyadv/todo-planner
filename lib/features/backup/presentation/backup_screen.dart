import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../categories/presentation/providers/category_providers.dart';
import '../../../core/widgets/undo_popup.dart';
import '../../export/data/tasks_pdf.dart';
import '../../export/domain/task_export.dart';
import '../../tasks/presentation/providers/task_providers.dart';
import '../data/drive_gateway.dart';
import '../data/safety_copy_store.dart';
import '../domain/backup_snapshot.dart';
import '../../settings/presentation/settings_providers.dart';
import 'backup_providers.dart';

/// Backup & restore: a JSON file, Google Drive, and undo for a restore.
class BackupScreen extends ConsumerStatefulWidget {
  const BackupScreen({super.key});

  @override
  ConsumerState<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends ConsumerState<BackupScreen> {
  bool _busy = false;
  String? _email;
  List<DriveBackup> _driveBackups = const [];
  List<SafetyCopy> _safetyCopies = const [];

  static final _dateFormat = DateFormat.yMMMd().add_jm();

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  void _toast(String message) {
    if (!mounted) return;
    showNoticePopup(context, message);
  }

  /// Reloads what the screen lists. Failures here are not worth a message:
  /// the buttons report their own errors when used.
  Future<void> _refresh() async {
    try {
      final copies = await ref.read(safetyCopyStoreProvider).list();
      if (mounted) setState(() => _safetyCopies = copies);
    } catch (_) {}

    final gateway = ref.read(driveGatewayProvider);
    if (!gateway.isConfigured) return;
    try {
      final email = await gateway.signedInEmail();
      final backups = email == null
          ? const <DriveBackup>[]
          : await ref.read(driveBackupServiceProvider).backups();
      if (mounted) {
        setState(() {
          _email = email;
          _driveBackups = backups;
        });
      }
    } catch (_) {}
  }

  /// Runs [action] with the busy bar on and turns failures into a message.
  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } on BackupException catch (e) {
      _toast(e.message);
    } on DriveException catch (e) {
      _toast(e.message);
    } catch (e) {
      _toast('Something went wrong: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
      await _refresh();
    }
  }

  /// Shows a dialog without the busy bar: the app is waiting for the user,
  /// not working.
  Future<T?> _ask<T>(Future<T?> Function() dialog) async {
    if (mounted) setState(() => _busy = false);
    try {
      return await dialog();
    } finally {
      if (mounted) setState(() => _busy = true);
    }
  }

  // ------------------------------------------------------------------ file

  Future<void> _export() => _run(() async {
    final svc = ref.read(backupServiceProvider);
    final saved = await ref
        .read(backupFileGatewayProvider)
        .save(svc.suggestedFileName(), await svc.exportJson());
    if (saved) _toast('Backup saved.');
  });

  /// CSV or PDF of every task (readable anywhere, not a backup).
  Future<void> _exportTasks({required bool pdf}) => _run(() async {
    final tasks = await ref.read(allTasksProvider.future);
    final categories = await ref.read(categoriesProvider.future);
    final rows = exportRows(tasks, {
      for (final c in categories) c.id: c.name,
    }, now: DateTime.now());
    final stamp = DateFormat('yyyyMMdd-HHmm').format(DateTime.now());
    final gateway = ref.read(backupFileGatewayProvider);
    final saved = pdf
        ? await gateway.saveBytes(
            'tasks-$stamp.pdf',
            await buildTasksPdf(rows, title: 'TODO Planner: my tasks'),
            'application/pdf',
          )
        : await gateway.saveBytes(
            'tasks-$stamp.csv',
            Uint8List.fromList(utf8.encode(buildTasksCsv(rows))),
            'text/csv',
          );
    if (saved) _toast('Saved ${rows.length} tasks.');
  });

  Future<void> _import() => _run(() async {
    final text = await ref.read(backupFileGatewayProvider).pick();
    if (text == null) return;
    await _confirmAndRestore(ref.read(backupServiceProvider).parse(text));
  });

  // ----------------------------------------------------------------- drive

  Future<void> _driveSignIn() => _run(() async {
    await ref.read(driveGatewayProvider).signIn();
  });

  Future<void> _driveSignOut() => _run(() async {
    await ref.read(driveGatewayProvider).signOut();
    if (mounted) {
      setState(() {
        _email = null;
        _driveBackups = const [];
      });
    }
  });

  Future<void> _driveBackup() => _run(() async {
    await ref.read(driveBackupServiceProvider).backupNow();
    _toast('Backed up to ${ref.read(driveGatewayProvider).cloudName}.');
  });

  Future<void> _driveRestore() => _run(() async {
    final service = ref.read(driveBackupServiceProvider);
    final backups = await service.backups();
    if (backups.isEmpty) {
      _toast('No backups in ${ref.read(driveGatewayProvider).cloudName} yet.');
      return;
    }
    if (!mounted) return;
    final chosen = backups.length == 1
        ? backups.first
        : await _ask(
            () => showDialog<DriveBackup>(
              context: context,
              builder: (ctx) => SimpleDialog(
                title: Text(
                  'Restore from ${ref.read(driveGatewayProvider).cloudName}',
                ),
                children: [
                  for (final b in backups)
                    SimpleDialogOption(
                      onPressed: () => Navigator.pop(ctx, b),
                      child: Text(
                        '${_dateFormat.format(b.modified.toLocal())}'
                        '  (${_size(b.sizeBytes)})',
                      ),
                    ),
                ],
              ),
            ),
          );
    if (chosen == null) return;
    await _confirmAndRestore(await service.fetch(chosen));
  });

  // ---------------------------------------------------------- safety copies

  Future<void> _restoreSafety(SafetyCopy copy) => _run(() async {
    final json = await ref.read(safetyCopyStoreProvider).read(copy.name);
    await _confirmAndRestore(ref.read(backupServiceProvider).parse(json));
  });

  // --------------------------------------------------------------- restore

  Future<void> _confirmAndRestore(BackupSnapshot snapshot) async {
    final s = snapshot.summary;
    if (!mounted) return;
    final ok = await _ask(
      () => showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          scrollable: true,
          title: const Text('Replace all data?'),
          content: Text(
            'Backup from ${_dateFormat.format(s.createdAt.toLocal())}: '
            '${s.tasks} ${s.tasks == 1 ? 'task' : 'tasks'}, '
            '${s.categories} ${s.categories == 1 ? 'category' : 'categories'}.'
            '\n\nEverything in the app now is replaced. Your current data is '
            'saved first as a safety copy, so you can undo this.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Replace'),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    await ref.read(backupServiceProvider).restore(snapshot);
    _toast('Restored ${s.tasks} ${s.tasks == 1 ? 'task' : 'tasks'}.');
  }

  String _size(int bytes) =>
      bytes < 1024 ? '$bytes B' : '${(bytes / 1024).toStringAsFixed(1)} KB';

  String _autoSubtitle(WidgetRef ref) {
    final last = ref.watch(lastAutoBackupProvider).value;
    final when = last?.$1;
    final error = last?.$2;
    if (error != null && when == null) {
      return 'On close and sign out. Last try failed: $error';
    }
    if (when == null) return 'When you close the app or sign out';
    return 'When you close the app or sign out. Last: '
        '${_dateFormat.format(when.toLocal())}';
  }

  // ----------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final gateway = ref.watch(driveGatewayProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Backup & restore'),
        bottom: _busy
            ? const PreferredSize(
                preferredSize: Size.fromHeight(4),
                child: LinearProgressIndicator(),
              )
            : null,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _Section(
            title: 'Backup file',
            children: [
              ListTile(
                leading: const Icon(Icons.file_upload_outlined),
                title: const Text('Export to file'),
                subtitle: const Text('Save a copy of all your data.'),
                enabled: !_busy,
                onTap: _export,
              ),
              ListTile(
                leading: const Icon(Icons.table_chart_outlined),
                title: const Text('Export tasks as CSV'),
                subtitle: const Text('For Excel or Google Sheets.'),
                enabled: !_busy,
                onTap: () => _exportTasks(pdf: false),
              ),
              ListTile(
                leading: const Icon(Icons.picture_as_pdf_outlined),
                title: const Text('Export tasks as PDF'),
                subtitle: const Text(
                  'A printable list (Latin text only; CSV keeps every language).',
                ),
                enabled: !_busy,
                onTap: () => _exportTasks(pdf: true),
              ),
              ListTile(
                leading: const Icon(Icons.file_download_outlined),
                title: const Text('Import from file'),
                subtitle: const Text('Replace your data with a backup file.'),
                enabled: !_busy,
                onTap: _import,
              ),
            ],
          ),
          const SizedBox(height: 12),
          _Section(
            title: gateway.cloudName,
            children: [
              if (!gateway.isConfigured)
                ListTile(
                  leading: const Icon(Icons.cloud_off_outlined),
                  title: const Text('Not set up in this build'),
                  subtitle: Text(
                    '${gateway.cloudName} backup needs the sign-in set up. '
                    'Steps are in ${gateway.setupDoc}.',
                  ),
                )
              else if (_email == null)
                ListTile(
                  leading: const Icon(Icons.cloud_outlined),
                  title: Text('Connect ${gateway.cloudName}'),
                  subtitle: Text(
                    'Backups go to a private app folder in your '
                    '${gateway.cloudName}.',
                  ),
                  enabled: !_busy,
                  onTap: _driveSignIn,
                )
              else ...[
                ListTile(
                  leading: const Icon(Icons.account_circle_outlined),
                  title: Text(_email!),
                  subtitle: Text(
                    _driveBackups.isEmpty
                        ? 'Backups are saved to this ${gateway.cloudName}. '
                              'None yet.'
                        : 'Saved in this ${gateway.cloudName}. Last backup: '
                              '${_dateFormat.format(_driveBackups.first.modified.toLocal())}',
                  ),
                  trailing: gateway is GoogleDriveGateway
                      ? null
                      : TextButton(
                          onPressed: _busy ? null : _driveSignOut,
                          child: const Text('Sign out'),
                        ),
                ),
                ListTile(
                  leading: const Icon(Icons.cloud_upload_outlined),
                  title: const Text('Back up now'),
                  enabled: !_busy,
                  onTap: _driveBackup,
                ),
                ListTile(
                  leading: const Icon(Icons.cloud_download_outlined),
                  title: Text('Restore from ${gateway.cloudName}'),
                  enabled: !_busy,
                  onTap: _driveRestore,
                ),
                SwitchListTile(
                  secondary: const Icon(Icons.schedule_send_outlined),
                  title: const Text('Back up automatically'),
                  subtitle: Text(_autoSubtitle(ref)),
                  value:
                      ref
                          .watch(appSettingsControllerProvider)
                          .value
                          ?.autoBackup ??
                      true,
                  onChanged: ref
                      .read(appSettingsControllerProvider.notifier)
                      .setAutoBackup,
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: Text(
                    'Only this app can open this file. One backup is kept: it is '
                    'replaced each time you close the app or sign out.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ],
          ),
          if (_safetyCopies.isNotEmpty) ...[
            const SizedBox(height: 12),
            _Section(
              title: 'Undo a restore',
              children: [
                for (final c in _safetyCopies)
                  ListTile(
                    leading: const Icon(Icons.history),
                    title: Text(
                      'Data from ${_dateFormat.format(c.createdAt.toLocal())}',
                    ),
                    subtitle: const Text('Saved just before a restore'),
                    trailing: TextButton(
                      onPressed: _busy ? null : () => _restoreSafety(c),
                      child: const Text('Restore'),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
            child: Text(title, style: Theme.of(context).textTheme.titleSmall),
          ),
          ...children,
        ],
      ),
    );
  }
}
