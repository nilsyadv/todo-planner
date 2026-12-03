import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../auth/domain/account.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../settings/presentation/settings_providers.dart';

const genderChoices = ['Female', 'Male', 'Other', 'Prefer not to say'];

/// Edit name, date of birth and gender. Providers share only some of these,
/// so the person can fill the rest in. Saved on this device only.
Future<void> showProfileDialog(
  BuildContext context,
  WidgetRef ref,
  Account account,
) {
  return showDialog<void>(
    context: context,
    builder: (_) => _ProfileDialog(account: account, ref: ref),
  );
}

class _ProfileDialog extends StatefulWidget {
  const _ProfileDialog({required this.account, required this.ref});

  final Account account;
  final WidgetRef ref;

  @override
  State<_ProfileDialog> createState() => _ProfileDialogState();
}

class _ProfileDialogState extends State<_ProfileDialog> {
  late final _name = TextEditingController(text: widget.account.name);
  late DateTime? _birthday = widget.account.birthday;
  late String? _gender = widget.account.gender;
  late String? _photoPath = widget.account.photoPath;
  late String? _photoUrl = widget.account.photoUrl;
  bool _photoChanged = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    final path = await widget.ref
        .read(userMediaProvider)
        .pickImage('avatar-${widget.account.tenantKey}');
    if (path != null && mounted) {
      setState(() {
        _photoPath = path;
        _photoChanged = true;
      });
    }
  }

  Future<void> _pickBirthday() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _birthday ?? DateTime(now.year - 25),
      firstDate: DateTime(1900),
      lastDate: now,
      helpText: 'Date of birth',
    );
    if (picked != null) setState(() => _birthday = picked);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      title: const Text('Your profile'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Column(
              children: [
                Builder(
                  builder: (context) {
                    final ImageProvider? image =
                        _photoPath != null && File(_photoPath!).existsSync()
                        ? FileImage(File(_photoPath!))
                        : (_photoUrl == null ? null : NetworkImage(_photoUrl!));
                    return CircleAvatar(
                      radius: 44,
                      backgroundColor: Theme.of(context)
                          .colorScheme
                          .primaryContainer,
                      foregroundImage: image,
                      onForegroundImageError: image == null ? null : (_, _) {},
                      child: const Icon(Icons.person, size: 40),
                    );
                  },
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    TextButton.icon(
                      onPressed: _pickPhoto,
                      icon: const Icon(Icons.photo_camera_outlined),
                      label: const Text('Change photo'),
                    ),
                    if (_photoPath != null || _photoUrl != null)
                      TextButton(
                        onPressed: () => setState(() {
                          _photoPath = null;
                          _photoUrl = null;
                          _photoChanged = true;
                        }),
                        child: const Text('Remove'),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _name,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(labelText: 'Name'),
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: _pickBirthday,
            icon: const Icon(Icons.cake_outlined),
            label: Text(
              _birthday == null
                  ? 'Date of birth'
                  : DateFormat.yMMMMd().format(_birthday!),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(height: 16),
          Text('Gender', style: Theme.of(context).textTheme.labelLarge),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final g in genderChoices)
                ChoiceChip(
                  label: Text(g),
                  selected: _gender == g,
                  onSelected: (on) => setState(() => _gender = on ? g : null),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Kept on this device.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () async {
            await widget.ref
                .read(authControllerProvider.notifier)
                .updateProfile(
                  name: _name.text.trim().isEmpty ? null : _name.text.trim(),
                  birthday: _birthday,
                  clearBirthday: _birthday == null,
                  gender: _gender,
                  clearGender: _gender == null,
                  photoPath: _photoChanged ? _photoPath : null,
                  clearPhoto: _photoChanged && _photoPath == null,
                );
            if (context.mounted) Navigator.pop(context);
          },
          child: const Text('Save'),
        ),
      ],
    );
  }
}
