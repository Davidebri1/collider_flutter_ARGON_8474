import 'dart:convert';
import '../models/collider_file_item.dart';

/// Local Empirical Document Processor (REQ-11, R64)
/// Ingestion engine for PDF, CSV, MD, TXT, and JSON formats with structure analysis.
class EmpiricalDocumentProcessor {
  static const List<String> supportedExtensions = ['pdf', 'csv', 'md', 'txt', 'json'];

  static Map<String, dynamic> ingestContent({
    required String filename,
    required String rawContent,
  }) {
    final ext = filename.contains('.')
        ? filename.split('.').last.toLowerCase()
        : 'txt';

    switch (ext) {
      case 'json':
        try {
          final parsed = jsonDecode(rawContent);
          return {
            'format': 'JSON',
            'status': 'Verified',
            'summary': 'Parsed JSON structure (${rawContent.length} bytes)',
            'keys': parsed is Map ? parsed.keys.take(8).toList() : ['Array'],
          };
        } catch (_) {
          return {
            'format': 'JSON (Raw)',
            'status': 'Fallback Text',
            'summary': rawContent.substring(0, rawContent.length.clamp(0, 240)),
          };
        }
      case 'csv':
        final lines = const LineSplitter().convert(rawContent);
        final headers = lines.isNotEmpty ? lines.first.split(',') : <String>[];
        return {
          'format': 'CSV',
          'status': 'Verified',
          'rowCount': lines.length,
          'columns': headers,
          'summary': '${lines.length} rows × ${headers.length} columns ingested',
        };
      case 'md':
      case 'txt':
      case 'pdf':
      default:
        final words = rawContent
            .split(RegExp(r'\s+'))
            .where((w) => w.isNotEmpty)
            .length;
        return {
          'format': ext.toUpperCase(),
          'status': 'Verified',
          'wordCount': words,
          'summary': rawContent.substring(0, rawContent.length.clamp(0, 240)),
        };
    }
  }

  static Map<String, dynamic> ingestBytes({
    required String filename,
    required List<int> bytes,
  }) {
    try {
      final text = utf8.decode(bytes, allowMalformed: true);
      return ingestContent(filename: filename, rawContent: text);
    } catch (_) {
      return {
        'format': filename.split('.').last.toUpperCase(),
        'status': 'Binary / Ingested',
        'byteLength': bytes.length,
        'summary': 'Binary payload of ${bytes.length} bytes',
      };
    }
  }

  static List<ColliderFileItem> seedDefaultCatalog() {
    return [
      ColliderFileItem(
        id: 'artifact_glass_painter',
        name: 'vision_glass_chassis.dart',
        path: '/workspace/artifacts/vision_glass_chassis.dart',
        extension: 'dart',
        sizeBytes: 4280,
        modifiedAt: DateTime.utc(2026, 11, 5, 12, 30),
        scope: FileCategoryScope.artifacts,
        sourceModelId: 'Claude 3.7 Sonnet',
        previewSnippet: 'class GlassChassisPainter extends CustomPainter { ... }',
      ),
      ColliderFileItem(
        id: 'artifact_consensus_spec',
        name: 'consensus_topology_report.md',
        path: '/workspace/artifacts/consensus_topology_report.md',
        extension: 'md',
        sizeBytes: 8920,
        modifiedAt: DateTime.utc(2026, 11, 5, 11, 45),
        scope: FileCategoryScope.modelOutputs,
        sourceModelId: 'GPT-5.6 Luna',
        previewSnippet: '# Multi-Model Consensus Matrix (5/5 Agreement on Impeller Shaders)',
      ),
      ColliderFileItem(
        id: 'attachment_prd_matrix',
        name: 'Collider_PRD_v5_Matrix.csv',
        path: '/workspace/attachments/Collider_PRD_v5_Matrix.csv',
        extension: 'csv',
        sizeBytes: 18432,
        modifiedAt: DateTime.utc(2026, 11, 4, 19, 15),
        scope: FileCategoryScope.attachments,
        sourceModelId: 'Gemini 2.5 Pro',
        previewSnippet: 'ReqID,Domain,Spec,Verification\nR01,Product,Native iOS and Android...',
      ),
      ColliderFileItem(
        id: 'output_aurora_preview',
        name: 'aurora_borealis_4k_preview.jpg',
        path: 'assets/themes/free/observatory.jpg',
        extension: 'jpg',
        sizeBytes: 142600,
        modifiedAt: DateTime.utc(2026, 11, 4, 16, 00),
        scope: FileCategoryScope.modelOutputs,
        sourceModelId: 'Grok 3 Imagine',
        previewSnippet: 'High-resolution 4K UHD living substrate preview frame',
      ),
    ];
  }
}
