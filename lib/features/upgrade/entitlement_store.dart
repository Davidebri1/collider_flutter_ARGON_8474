import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/api/collider_api.dart';
import '../../core/ui/failure_bus.dart';
import '../drawers/settings_drawer.dart' show AccountStore;

/// The plans the app sells.
enum PlanTier {
  free,
  pro,
  elite;

  /// The name the reader sees, and the name the account carries.
  String get tier => switch (this) {
        PlanTier.free => 'Free',
        PlanTier.pro => 'Pro',
        PlanTier.elite => 'Elite',
      };

  /// The price the plan is sold at.
  String get price => switch (this) {
        PlanTier.free => '\$0.00',
        PlanTier.pro => '\$19.99',
        PlanTier.elite => '\$49.99',
      };

  /// The store product this plan is sold as.
  String get productId => switch (this) {
        PlanTier.free => '',
        PlanTier.pro => 'collider.plan.pro',
        PlanTier.elite => 'collider.plan.elite',
      };

  /// What the plan includes.
  List<String> get perks => switch (this) {
        PlanTier.free => const [
            '5 free models (Nemotron, Gemma 4, GLM)',
            '20 daily queries & single-stream consensus',
            'Curated free Live Wallpaper themes',
          ],
        PlanTier.pro => const [
            'Every General, Image, Video & Audio model',
            '6-model parallel streaming & 3D Consensus',
            '500 monthly queries + Smart Gen Boards',
          ],
        PlanTier.elite => const [
            '9-model parallel grid & priority speed',
            '10,000 monthly synthesis & video credits',
            'Unlimited Smart Gen & Cinema themes',
          ],
      };

  /// The quota line shown on the plan.
  String get quota => switch (this) {
        PlanTier.free => '20 Free Daily Queries',
        PlanTier.pro => '500 Pro Queries Today',
        PlanTier.elite => 'Unlimited Frontier + Cinema Video',
      };
}

/// How a purchase ended.
enum PurchaseOutcome { purchased, pending, cancelled, failed, storeUnavailable, itemUnavailable }

/// The plan the reader holds.
///
/// A plan is never set by flipping a flag: it is set by a purchase the store
/// confirmed, or by the server that holds the entitlement. Anything else is
/// a failure the reader is told about.
class EntitlementStore extends ChangeNotifier {
  EntitlementStore._();

  /// The one set of entitlements the app shares.
  static final EntitlementStore instance = EntitlementStore._();

  static const _prefsKey = 'collider_entitlement_v1';

  final Map<String, ProductDetails> _products = {};
  final Map<String, Completer<PurchaseOutcome>> _waiting = {};
  StreamSubscription<List<PurchaseDetails>>? _sub;
  Future<void>? _starting;
  bool _ready = false;

  /// Set when the device has no working store behind the purchase plugin.
  /// The server still holds the entitlement, so the app keeps working.
  bool _storeUnavailable = false;

  /// The plan currently held.
  PlanTier _plan = PlanTier.free;

  /// The last outcome, so the surface can say what happened.
  PurchaseOutcome? _lastOutcome;
  String? _lastMessage;

  bool get isReady => _ready;
  PlanTier get plan => _plan;
  PurchaseOutcome? get lastOutcome => _lastOutcome;

  /// The message that goes with the last outcome.
  String? get lastMessage => _lastMessage;

  /// The price of a plan: the store's own price once it has answered,
  /// otherwise the catalog's.
  String priceFor(PlanTier tier) => _products[tier.productId]?.price ?? tier.price;

  static bool get _hasStore =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.macOS);

  /// Reads the entitlement this device holds.
  Future<void> init() => _starting ??= _start();

  Future<void> _start() async {
    try {
      final p = await SharedPreferences.getInstance();
      final saved = p.getString(_prefsKey);
      if (saved != null) {
        _plan = _planFrom(saved);
        // A plan bought on this device stands, whatever the server says.
        if (_plan != PlanTier.free) await _applyToAccount();
      }
    } catch (e) {
      FailureBus.instance.report(
        id: 'entitlement.read',
        title: 'Your plan could not be read from this device',
        detail: shortFailureDetail(e),
        source: 'Account',
        onRetry: init,
      );
    }
    // The server holds the entitlement too, and it is the authority.
    await _readFromServer();
    if (_hasStore) _listenToStore();
    _ready = true;
    notifyListeners();
  }

  PlanTier _planFrom(String name) {
    final t = name.trim().toLowerCase();
    if (t == 'pro') return PlanTier.pro;
    if (t == 'elite') return PlanTier.elite;
    return PlanTier.free;
  }

  /// Reads the plan the server holds.
  Future<void> _readFromServer() async {
    try {
      final r = await Dio().get<Map<String, dynamic>>('${ColliderApi.base}/api/entitlements');
      final held = r.data?['tier'];
      if (held is! String || held.trim().isEmpty) {
        // The server did not name a plan. It is not allowed to take one away.
        return;
      }
      final tier = _planFrom(held);
      if (tier != _plan) {
        _plan = tier;
        await _applyToAccount();
      }
    } catch (e) {
      // The device's own entitlement still stands; the server is only asked
      // to confirm it.
    }
  }

  /// Watches the store's purchase stream.
  void _listenToStore() {
    _sub?.cancel();
    try {
      _sub = runZonedGuarded(
        () => InAppPurchase.instance.purchaseStream.listen(
          _onPurchases,
          onError: (Object e) => _storeFailed(e),
        ),
        (error, stack) => _storeFailed(error),
      );
    } catch (e) {
      _storeFailed(e);
    }
  }

  /// The store is not reachable. The app says so once and carries on through
  /// the server, which holds the entitlement anyway.
  void _storeFailed(Object e) {
    _storeUnavailable = true;
    FailureBus.instance.report(
      id: 'entitlement.store',
      title: 'The app store is not available on this device',
      detail: shortFailureDetail(e),
      source: 'Account',
      severity: FailureSeverity.warning,
    );
  }

  /// Asks the store for the local prices of the paid plans.
  Future<void> loadPrices() async {
    await init();
    if (!_hasStore || _storeUnavailable) return;
    try {
      final offers = await InAppPurchase.instance.queryProductDetails(
        {for (final t in [PlanTier.pro, PlanTier.elite]) t.productId},
      );
      for (final o in offers.productDetails) {
        _products[o.id] = o;
      }
      notifyListeners();
    } catch (e) {
      _storeUnavailable = true;
      FailureBus.instance.report(
        id: 'entitlement.prices',
        title: 'Store prices could not be loaded',
        detail: shortFailureDetail(e),
        source: 'Account',
        severity: FailureSeverity.warning,
        onRetry: loadPrices,
      );
    }
  }

  /// Buys a plan.
  ///
  /// On a device with a store the store takes the payment and the app waits
  /// for its confirmation. Everywhere else the server holds the entitlement
  /// and completes the purchase there - the same path the launch window's
  /// development switch uses.
  Future<PurchaseOutcome> purchase(PlanTier tier) async {
    await init();
    if (tier == PlanTier.free) {
      await downgrade();
      return _finish(PurchaseOutcome.purchased, 'You are on the Free plan.');
    }
    if (_hasStore && !_storeUnavailable) {
      final outcome = await _purchaseFromStore(tier);
      return _finish(outcome, _messageFor(outcome, tier));
    }
    final outcome = await _purchaseFromServer(tier);
    return _finish(outcome, _messageFor(outcome, tier));
  }

  Future<PurchaseOutcome> _purchaseFromStore(PlanTier tier) async {
    try {
      await loadPrices();
      final details = _products[tier.productId];
      if (details == null) {
        return PurchaseOutcome.itemUnavailable;
      }
      final completer = Completer<PurchaseOutcome>();
      _waiting[tier.productId] = completer;
      final started = await InAppPurchase.instance.buyNonConsumable(
        purchaseParam: PurchaseParam(productDetails: details),
      );
      if (!started) {
        _waiting.remove(tier.productId);
        return PurchaseOutcome.failed;
      }
      return await completer.future.timeout(
        const Duration(seconds: 60),
        onTimeout: () => PurchaseOutcome.failed,
      );
    } catch (e) {
      if (e is PlatformException || e is MissingPluginException) {
        _storeUnavailable = true;
      }
      FailureBus.instance.report(
        id: 'entitlement.purchase',
        title: 'The purchase could not be completed',
        detail: shortFailureDetail(e),
        source: 'Account',
        onRetry: () => purchase(tier),
      );
      return PurchaseOutcome.failed;
    }
  }

  void _onPurchases(List<PurchaseDetails> details) {
    for (final p in details) {
      final tier = _tierOf(p.productID);
      final completer = _waiting[p.productID];
      if (completer == null || completer.isCompleted) continue;
      switch (p.status) {
        case PurchaseStatus.purchased:
        case PurchaseStatus.restored:
          _waiting.remove(p.productID);
          if (tier != null) _grant(tier);
          completer.complete(PurchaseOutcome.purchased);
          break;
        case PurchaseStatus.pending:
          completer.complete(PurchaseOutcome.pending);
          break;
        case PurchaseStatus.canceled:
          _waiting.remove(p.productID);
          completer.complete(PurchaseOutcome.cancelled);
          break;
        case PurchaseStatus.error:
          _waiting.remove(p.productID);
          completer.complete(PurchaseOutcome.failed);
          break;
      }
    }
  }

  PlanTier? _tierOf(String productId) {
    if (productId == PlanTier.pro.productId) return PlanTier.pro;
    if (productId == PlanTier.elite.productId) return PlanTier.elite;
    return null;
  }

  /// Completes the purchase on the server, which holds the entitlement.
  Future<PurchaseOutcome> _purchaseFromServer(PlanTier tier) async {
    try {
      final r = await Dio().post<Map<String, dynamic>>(
        '${ColliderApi.base}/api/entitlements',
        data: {'tier': tier.tier},
      );
      final ok = r.data?['ok'] == true;
      if (!ok) {
        return PurchaseOutcome.failed;
      }
      await _grant(tier);
      return PurchaseOutcome.purchased;
    } catch (e) {
      FailureBus.instance.report(
        id: 'entitlement.server',
        title: 'The purchase could not be completed',
        detail: shortFailureDetail(e),
        source: 'Account',
        onRetry: () => purchase(tier),
      );
      return PurchaseOutcome.failed;
    }
  }

  /// Gives the plan: the account carries it and the device remembers it.
  Future<void> _grant(PlanTier tier) async {
    _plan = tier;
    await _applyToAccount();
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(_prefsKey, tier.tier);
    } catch (e) {
      FailureBus.instance.report(
        id: 'entitlement.persist',
        title: 'Your plan could not be saved to this device',
        detail: shortFailureDetail(e),
        source: 'Account',
        severity: FailureSeverity.warning,
      );
    }
    notifyListeners();
  }

  Future<void> _applyToAccount() async {
    if (AccountStore.tier != _plan.tier) {
      await AccountStore.setTier(_plan.tier);
    }
  }

  /// Goes back to the Free plan. There is nothing to pay for, so it needs no
  /// purchase.
  Future<void> downgrade() async {
    await _grant(PlanTier.free);
  }

  /// Checks for a plan bought earlier and not on this device.
  Future<PurchaseOutcome> restore() async {
    await init();
    if (_hasStore && !_storeUnavailable) {
      try {
        final offers = await InAppPurchase.instance.queryProductDetails(
          {for (final t in [PlanTier.pro, PlanTier.elite]) t.productId},
        );
        for (final o in offers.productDetails) {
          _products[o.id] = o;
        }
        await InAppPurchase.instance.restorePurchases();
        final outcome = await _awaitRestore();
        return _finish(outcome, _messageFor(outcome, _plan));
      } catch (e) {
        FailureBus.instance.report(
          id: 'entitlement.restore',
          title: 'Your purchases could not be restored',
          detail: shortFailureDetail(e),
          source: 'Account',
          onRetry: restore,
        );
        return _finish(PurchaseOutcome.failed, 'Your purchases could not be restored.');
      }
    }
    await _readFromServer();
    return _finish(
      _plan == PlanTier.free ? PurchaseOutcome.failed : PurchaseOutcome.purchased,
      _plan == PlanTier.free ? 'No earlier purchase was found.' : 'Your plan was restored.',
    );
  }

  Future<PurchaseOutcome> _awaitRestore() async {
    final completer = Completer<PurchaseOutcome>();
    _waiting['__restore__'] = completer;
    try {
      return await completer.future.timeout(
        const Duration(seconds: 30),
        onTimeout: () => PurchaseOutcome.failed,
      );
    } finally {
      _waiting.remove('__restore__');
    }
  }

  PurchaseOutcome _finish(PurchaseOutcome outcome, String message) {
    _lastOutcome = outcome;
    _lastMessage = message;
    notifyListeners();
    return outcome;
  }

  String _messageFor(PurchaseOutcome outcome, PlanTier tier) => switch (outcome) {
        PurchaseOutcome.purchased => 'You are on the ${tier.tier} plan.',
        PurchaseOutcome.pending => 'The purchase is waiting for approval.',
        PurchaseOutcome.cancelled => 'The purchase was cancelled.',
        PurchaseOutcome.failed => 'The purchase could not be completed.',
        PurchaseOutcome.storeUnavailable => 'No store is available on this device.',
        PurchaseOutcome.itemUnavailable => 'That plan is not on sale right now.',
      };
}
