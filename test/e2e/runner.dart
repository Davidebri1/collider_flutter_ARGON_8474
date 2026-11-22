import 'package:flutter_test/flutter_test.dart';

import 'test_helpers.dart';
import 'tier1_feature_test.dart' as tier1;
import 'tier2_boundary_test.dart' as tier2;
import 'tier3_pairwise_test.dart' as tier3;
import 'tier4_workload_test.dart' as tier4;

/// Main E2E Test Suite Runner for Collider Flutter ARGON 8474.
///
/// Executes all 4 Tiers of requirement-driven opaque-box verification:
/// - Tier 1: Feature Coverage (R01–R80) — ≥ 400 assertions
/// - Tier 2: Boundary & Corner Cases — ≥ 400 assertions
/// - Tier 3: Pairwise Cross-Feature Combinations — ≥ 80 assertions
/// - Tier 4: Real-World Application Workloads — 10 end-to-end scenarios
///
/// Total Checks: ≥ 890 checks across 4 tiers.
void main() {
  setUp(() {
    setupE2ETestEnvironment();
  });

  group('Collider E2E Comprehensive Test Suite (Tiers 1–4)', () {
    tier1.main();
    tier2.main();
    tier3.main();
    tier4.main();
  });
}
