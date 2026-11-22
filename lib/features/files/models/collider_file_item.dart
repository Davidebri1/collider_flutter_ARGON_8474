import '../../../core/api/collider_api.dart';

enum FileCategoryScope {
  all,
  artifacts,
  attachments,
  modelOutputs,
  localSystem,
  uploaded,
  generated,
  purchased,
  downloaded,
}

enum SortBy {
  date,
  name,
  size,
  type,
}

class ColliderFileItem {
  final String id;
  final String name;
  final String path;
  final String extension;
  final int sizeBytes;
  final DateTime modifiedAt;
  final FileCategoryScope scope;
  final String? sourceModelId;
  final String? previewSnippet;
  final bool isDirectory;

  const ColliderFileItem({
    required this.id,
    required this.name,
    required this.path,
    required this.extension,
    required this.sizeBytes,
    required this.modifiedAt,
    required this.scope,
    this.sourceModelId,
    this.previewSnippet,
    this.isDirectory = false,
  });

  String get formattedSize {
    if (isDirectory) return 'Folder';
    if (sizeBytes < 1024) return '$sizeBytes B';
    if (sizeBytes < 1024 * 1024) {
      return '${(sizeBytes / 1024).toStringAsFixed(1)} KB';
    }
    return '${(sizeBytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  static String extractFileName(String rawPath) {
    final normalized = rawPath.replaceAll(r'\', '/');
    final segments = normalized.split('/');
    return segments.isNotEmpty ? segments.last : rawPath;
  }

  static String extractExtension(String filename) {
    if (!filename.contains('.')) return '';
    return filename.split('.').last.toLowerCase();
  }

  ColliderFile toColliderFile() {
    return ColliderFile(
      name,
      scope.name,
      sizeBytes,
      modifiedAt,
      extension.isNotEmpty ? extension : 'document',
      path,
      model: sourceModelId ?? '',
    );
  }

  static ColliderFileItem fromColliderFile(ColliderFile file) {
    final ext = extractExtension(file.name);
    final FileCategoryScope determinedScope;
    switch (file.source) {
      case 'artifacts':
        determinedScope = FileCategoryScope.artifacts;
        break;
      case 'attachments':
        determinedScope = FileCategoryScope.attachments;
        break;
      case 'generated':
      case 'modelOutputs':
        determinedScope = FileCategoryScope.modelOutputs;
        break;
      case 'purchased':
        determinedScope = FileCategoryScope.purchased;
        break;
      case 'uploaded':
        determinedScope = FileCategoryScope.uploaded;
        break;
      case 'downloaded':
        determinedScope = FileCategoryScope.downloaded;
        break;
      default:
        determinedScope = FileCategoryScope.all;
    }

    return ColliderFileItem(
      id: file.url.isNotEmpty ? file.url : '${file.source}_${file.name}',
      name: file.name,
      path: file.url,
      extension: ext.isNotEmpty ? ext : file.kind,
      sizeBytes: file.size,
      modifiedAt: file.modified,
      scope: determinedScope,
      sourceModelId: file.model.isNotEmpty ? file.model : null,
    );
  }
}
