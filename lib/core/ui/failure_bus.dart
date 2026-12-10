import 'package:flutter/foundation.dart';

/// How bad a failure is.
///
/// A degradation - the app still works, but something is not being delivered
/// live - is not the same as an outright failure, and the two must not look
/// the same on screen.
enum FailureSeverity {
  /// The work did not happen. The user needs to know and be able to retry.
  error,

  /// The work happened, but in a reduced form.
  warning,
}

/// The exception message, trimmed to a readable length for a failure notice.
String shortFailureDetail(Object e) {
  final s = e.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
  if (s.isEmpty) return 'No further detail.';
  return s.length <= 200 ? s : '${s.substring(0, 197)}...';
}

/// One failure, written down so the user can see what broke.
///
/// Every swallowed exception in the app becomes one of these instead of an
/// empty panel: a plain title, the specific detail, and - where the work can
/// be repeated - a retry action.
@immutable
class FailureReport {
  /// Stable identity. The same failure keeps the same id so a retry replaces
  /// it rather than stacking a second copy.
  final String id;

  /// What broke, in the user's words. Never a stack trace.
  final String title;

  /// The specific reason it broke.
  final String detail;

  /// Where it came from, so a report can be traced back to a surface.
  final String source;

  /// When it was first seen.
  final DateTime at;

  /// How bad it is.
  final FailureSeverity severity;

  /// Repeats the failed work, when repeating it can help.
  final VoidCallback? onRetry;

  const FailureReport({
    required this.id,
    required this.title,
    required this.detail,
    this.source = '',
    required this.at,
    this.severity = FailureSeverity.error,
    this.onRetry,
  });
}

/// The single place failures are collected.
///
/// A failure that is not written down is invisible, and an invisible failure
/// is indistinguishable from an empty result. Every catch block in the app
/// reports here first, then falls back to whatever it can still offer.
class FailureBus extends ChangeNotifier {
  FailureBus._();

  /// The one bus the whole app shares.
  static final FailureBus instance = FailureBus._();

  /// Old reports fall off the top so the strip can never grow without bound.
  static const int maxReports = 8;

  final List<FailureReport> _reports = [];

  /// The live failures, newest first.
  List<FailureReport> get reports => List.unmodifiable(_reports);

  bool get isEmpty => _reports.isEmpty;

  /// Records a failure. A repeat of the same failure refreshes the existing
  /// report instead of adding another one.
  void report({
    required String title,
    required String detail,
    String source = '',
    FailureSeverity severity = FailureSeverity.error,
    VoidCallback? onRetry,
    String? id,
  }) {
    final key = id ?? '$source|$title';
    final existing = _reports.indexWhere((r) => r.id == key);
    if (existing >= 0) {
      _reports[existing] = FailureReport(
        id: key,
        title: title,
        detail: detail,
        source: source,
        at: DateTime.now(),
        severity: severity,
        onRetry: onRetry,
      );
    } else {
      _reports.insert(
        0,
        FailureReport(
          id: key,
          title: title,
          detail: detail,
          source: source,
          at: DateTime.now(),
          severity: severity,
          onRetry: onRetry,
        ),
      );
      if (_reports.length > maxReports) {
        _reports.removeRange(maxReports, _reports.length);
      }
    }
    notifyListeners();
  }

  /// Takes one failure off the list.
  void dismiss(String id) {
    final before = _reports.length;
    _reports.removeWhere((r) => r.id == id);
    if (_reports.length != before) notifyListeners();
  }

  /// Takes every failure off the list.
  void clear() {
    if (_reports.isEmpty) return;
    _reports.clear();
    notifyListeners();
  }
}
