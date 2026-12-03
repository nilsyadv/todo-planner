// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'attachment_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(attachmentRepository)
final attachmentRepositoryProvider = AttachmentRepositoryProvider._();

final class AttachmentRepositoryProvider
    extends
        $FunctionalProvider<
          AttachmentRepository,
          AttachmentRepository,
          AttachmentRepository
        >
    with $Provider<AttachmentRepository> {
  AttachmentRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'attachmentRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$attachmentRepositoryHash();

  @$internal
  @override
  $ProviderElement<AttachmentRepository> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  AttachmentRepository create(Ref ref) {
    return attachmentRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AttachmentRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AttachmentRepository>(value),
    );
  }
}

String _$attachmentRepositoryHash() =>
    r'303fd7ab3a3ac557c7a0426891740056cc7af7c0';

@ProviderFor(attachmentFiles)
final attachmentFilesProvider = AttachmentFilesProvider._();

final class AttachmentFilesProvider
    extends
        $FunctionalProvider<AttachmentFiles, AttachmentFiles, AttachmentFiles>
    with $Provider<AttachmentFiles> {
  AttachmentFilesProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'attachmentFilesProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$attachmentFilesHash();

  @$internal
  @override
  $ProviderElement<AttachmentFiles> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  AttachmentFiles create(Ref ref) {
    return attachmentFiles(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AttachmentFiles value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AttachmentFiles>(value),
    );
  }
}

String _$attachmentFilesHash() => r'3351af392789d155e71012a9e1c13fdf01a763e6';

@ProviderFor(taskAttachments)
final taskAttachmentsProvider = TaskAttachmentsFamily._();

final class TaskAttachmentsProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<Attachment>>,
          List<Attachment>,
          Stream<List<Attachment>>
        >
    with $FutureModifier<List<Attachment>>, $StreamProvider<List<Attachment>> {
  TaskAttachmentsProvider._({
    required TaskAttachmentsFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'taskAttachmentsProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$taskAttachmentsHash();

  @override
  String toString() {
    return r'taskAttachmentsProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $StreamProviderElement<List<Attachment>> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<List<Attachment>> create(Ref ref) {
    final argument = this.argument as String;
    return taskAttachments(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is TaskAttachmentsProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$taskAttachmentsHash() => r'456fa99637b66b2d99d4b099c96bb6ecbb3b4765';

final class TaskAttachmentsFamily extends $Family
    with $FunctionalFamilyOverride<Stream<List<Attachment>>, String> {
  TaskAttachmentsFamily._()
    : super(
        retry: null,
        name: r'taskAttachmentsProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  TaskAttachmentsProvider call(String taskId) =>
      TaskAttachmentsProvider._(argument: taskId, from: this);

  @override
  String toString() => r'taskAttachmentsProvider';
}
