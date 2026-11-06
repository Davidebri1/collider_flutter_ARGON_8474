import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb, defaultTargetPlatform, TargetPlatform;
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/collider_api.dart';
import '../../../core/vision/vision_kit.dart';
import '../../drawers/settings_drawer.dart';

/// Plans (PRD Tiers, R07–R09): Free, Pro $19.99, Elite $49.99, Enterprise by contact.
/// Pro and Elite are auto-renewing subscriptions sold through the native stores (StoreKit / Google Play Billing).
/// Premium themes are sold one at a time in the Premium Theme Marketplace and are not part of any plan.
class PlanStore {
  PlanStore._();
  static final instance = PlanStore._();

  static const productIds = {'Pro': 'collider.pro.monthly', 'Elite': 'collider.elite.monthly'};

  static bool get hasStore =>
      !kIsWeb && (defaultTargetPlatform == TargetPlatform.iOS || defaultTargetPlatform == TargetPlatform.android);

  final Map<String, ProductDetails> products = {};
  final Map<String, Completer<String?>> _waiting = {};
  StreamSubscription<List<PurchaseDetails>>? _sub;
  Future<void>? _starting;

  Future<void> init() => _starting ??= _start();

  Future<void> _start() async {
    if (!hasStore) return;
    _sub ??= InAppPurchase.instance.purchaseStream.listen(_onPurchases, onError: (_) {});
    try {
      if (!await InAppPurchase.instance.isAvailable()) return;
      final r = await InAppPurchase.instance.queryProductDetails(productIds.values.toSet());
      for (final p in r.productDetails) {
        products[p.id] = p;
      }
    } catch (_) {}
  }

  String? _tierOf(String productId) =>
      productIds.entries.where((e) => e.value == productId).map((e) => e.key).firstOrNull;

  Future<void> _onPurchases(List<PurchaseDetails> list) async {
    for (final p in list) {
      final tier = _tierOf(p.productID);
      if (tier == null) continue; // a theme purchase; ThemePackStore handles it
      String? error;
      if (p.status == PurchaseStatus.purchased || p.status == PurchaseStatus.restored) {
        await AccountStore.setTier(tier);
      } else if (p.status == PurchaseStatus.error) {
        error = p.error?.message ?? 'The purchase did not go through.';
      } else if (p.status == PurchaseStatus.canceled) {
        error = 'Cancelled';
      }
      if (p.pendingCompletePurchase) {
        try {
          await InAppPurchase.instance.completePurchase(p);
        } catch (_) {}
      }
      final w = _waiting.remove(p.productID);
      if (w != null && !w.isCompleted && p.status != PurchaseStatus.pending) w.complete(error);
    }
  }

  /// Null when the plan is now active; otherwise what the store said.
  Future<String?> subscribe(String tier) async {
    await init();
    if (!hasStore) return 'Plans are bought in the Collider app for iPhone and Android.';
    final id = productIds[tier]!;
    var product = products[id];
    if (product == null) {
      try {
        final r = await InAppPurchase.instance.queryProductDetails({id});
        if (r.productDetails.isEmpty) return 'This plan is not available in your store yet.';
        product = products[id] = r.productDetails.first;
      } catch (_) {
        return 'The store is not reachable right now.';
      }
    }
    final done = Completer<String?>();
    _waiting[id] = done;
    try {
      if (!await InAppPurchase.instance.buyNonConsumable(purchaseParam: PurchaseParam(productDetails: product))) {
        _waiting.remove(id);
        return 'The purchase did not start.';
      }
    } catch (_) {
      _waiting.remove(id);
      return 'The purchase did not start.';
    }
    return done.future;
  }

  Future<void> restore() async {
    await init();
    if (!hasStore) return;
    try {
      await InAppPurchase.instance.restorePurchases();
    } catch (_) {}
  }
}

class UpgradeScreen extends StatefulWidget {
  final VoidCallback onClose;

  const UpgradeScreen({super.key, required this.onClose});

  @override
  State<UpgradeScreen> createState() => _UpgradeScreenState();
}

class _UpgradeScreenState extends State<UpgradeScreen> {
  String? _busy;
  String? _note;
  bool _contact = false;
  bool _sending = false;
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _company = TextEditingController();
  final _message = TextEditingController();

  static const _plans = [
    (
      'Free',
      r'$0',
      [
        'Up to 9 General models in view at once',
        '20 messages a day — one send counts once, however many models answer',
        'Smart Gen cards, boards and canvas',
        'Image, Video, Music and Coding are locked',
      ]
    ),
    (
      'Pro',
      r'$19.99 / month',
      [
        'Unlimited General messages',
        'Image, Video, Music and Coding open — up to 4 models each',
        'Media spends credits with daily, weekly and monthly caps',
        'Smart Genie on your cards and boards',
      ]
    ),
    (
      'Elite',
      r'$49.99 / month',
      [
        'Everything in Pro',
        'Attach a coding agent to Genie',
      ]
    ),
  ];

  @override
  void initState() {
    super.initState();
    AccountStore.load().then((_) => mounted ? setState(() {}) : null);
    PlanStore.instance.init().then((_) => mounted ? setState(() {}) : null);
  }

  @override
  void dispose() {
    for (final c in [_name, _email, _company, _message]) {
      c.dispose();
    }
    super.dispose();
  }

  String _price(String tier, String fallback) {
    final id = PlanStore.productIds[tier];
    final p = id == null ? null : PlanStore.instance.products[id];
    return p == null ? fallback : '${p.price} / month';
  }

  Future<void> _choose(String tier) async {
    if (tier == AccountStore.tier || _busy != null) return;
    if (tier == 'Free') {
      setState(() => _note = 'To return to Free, cancel your plan in your App Store or Google Play subscriptions.');
      return;
    }
    setState(() {
      _busy = tier;
      _note = null;
    });
    final err = await PlanStore.instance.subscribe(tier);
    if (!mounted) return;
    setState(() {
      _busy = null;
      _note = err == null ? 'You are on $tier.' : (err == 'Cancelled' ? null : err);
    });
  }

  Future<void> _sendContact() async {
    final email = _email.text.trim();
    if (_name.text.trim().isEmpty || !email.contains('@') || _message.text.trim().isEmpty) {
      setState(() => _note = 'Add your name, email and a message.');
      return;
    }
    setState(() {
      _sending = true;
      _note = null;
    });
    final err = await ColliderApi.instance.enterprise(
        name: _name.text.trim(), email: email, company: _company.text.trim(), message: _message.text.trim());
    if (!mounted) return;
    setState(() {
      _sending = false;
      if (err == null) {
        _contact = false;
        _note = 'Sent. A copy is on its way to $email, and we will reply there.';
        for (final c in [_name, _company, _message]) {
          c.clear();
        }
      } else {
        _note = 'Your message was not sent. Try again in a moment.';
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 820;
    final cards = [
      for (final (tier, price, features) in _plans) _tier(tier, _price(tier, price), features),
      _enterprise(),
    ];
    final footer = Padding(
      padding: const EdgeInsets.only(top: VSpace.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_note != null)
            Padding(
              padding: const EdgeInsets.only(bottom: VSpace.xs),
              child: Text(_note!, textAlign: TextAlign.center, style: VType.footnote(color: VColors.textSecondary)),
            ),
          if (PlanStore.hasStore)
            VButton(label: 'Restore Purchases', dense: true, variant: VButtonVariant.ghost, onTap: PlanStore.instance.restore),
          Text('Premium themes are sold one at a time and are not included in any plan.',
              textAlign: TextAlign.center, style: VType.caption(color: VColors.textTertiary)),
        ],
      ),
    );
    return Stack(
      fit: StackFit.expand,
      children: [
        VScrim(onTap: widget.onClose, blur: true),
        SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(VSpace.md, 16, VSpace.md, 76),
              child: VWindow(
                title: 'Plans',
                centerTitle: true,
                maxWidth: wide ? 1080 : VOverlay.menuWidth(context) + 36,
                leading: VCircleButton(icon: Icons.close_rounded, tooltip: 'Close', onTap: widget.onClose),
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (wide)
                        IntrinsicHeight(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              for (var i = 0; i < cards.length; i++) ...[
                                if (i > 0) const SizedBox(width: VSpace.sm),
                                Expanded(child: cards[i]),
                              ],
                            ],
                          ),
                        )
                      else
                        for (var i = 0; i < cards.length; i++) ...[
                          if (i > 0) const SizedBox(height: VSpace.sm),
                          cards[i],
                        ],
                      footer,
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _frame({required bool current, required bool featured, required Widget child}) => AnimatedContainer(
        duration: VMotion.fast,
        padding: const EdgeInsets.all(VSpace.md),
        decoration: BoxDecoration(
          color: current
              ? Color.alphaBlend(VColors.accentBlue.withValues(alpha: 0.14), VColors.overlayLight)
              : (featured ? VColors.overlayLight : VColors.fillCell),
          borderRadius: BorderRadius.circular(VRadius.lg),
          border: Border.all(
            color: current ? VColors.accentBlue.withValues(alpha: 0.65) : (featured ? VColors.borderHeavy : VColors.borderSubtle),
            width: current ? 1.0 : 0.6,
          ),
        ),
        child: child,
      );

  Widget _features(List<String> features, bool current) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final f in features)
            Padding(
              padding: const EdgeInsets.only(bottom: VSpace.xxs),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Icon(Icons.check_rounded, size: 14, color: current ? VColors.accentBlue : VColors.textSecondary),
                ),
                const SizedBox(width: VSpace.xs),
                Expanded(child: Text(f, style: VType.footnote())),
              ]),
            ),
        ],
      );

  Widget _tier(String tier, String price, List<String> features) {
    final current = AccountStore.tier == tier;
    final cta = current
        ? 'Current Plan'
        : (_busy == tier ? 'Opening Store…' : (tier == 'Free' ? 'Switch to Free' : 'Upgrade to $tier'));
    return _frame(
      current: current,
      featured: tier == 'Pro',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Expanded(child: Text(tier, style: VType.headline())),
            Text(price, style: VType.headline()),
          ]),
          const SizedBox(height: VSpace.xs),
          _features(features, current),
          const SizedBox(height: VSpace.sm),
          VButton(
            label: cta,
            dense: true,
            expand: true,
            variant: current || tier == 'Pro' ? VButtonVariant.primary : VButtonVariant.secondary,
            onTap: current ? null : () => _choose(tier),
          ),
        ],
      ),
    );
  }

  Widget _field(TextEditingController c, String hint, {int lines = 1, TextInputType? type}) => Padding(
        padding: const EdgeInsets.only(bottom: VSpace.xs),
        child: VRecessed(
          radius: VRadius.row,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: TextField(
            controller: c,
            minLines: lines,
            maxLines: lines,
            keyboardType: type,
            style: VType.body(),
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: VType.body(color: VColors.textTertiary),
              border: InputBorder.none,
              isDense: true,
            ),
          ),
        ),
      );

  Widget _enterprise() => _frame(
        current: false,
        featured: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Enterprise', style: VType.headline()),
            const SizedBox(height: VSpace.xs),
            if (!_contact) ...[
              _features(const ['Plans for teams and organizations', 'Tell us what you need and we will reply by email'], false),
              const SizedBox(height: VSpace.sm),
              VButton(
                  label: 'Contact Us',
                  dense: true,
                  expand: true,
                  variant: VButtonVariant.secondary,
                  onTap: () => setState(() => _contact = true)),
            ] else ...[
              _field(_name, 'Name'),
              _field(_email, 'Email', type: TextInputType.emailAddress),
              _field(_company, 'Company'),
              _field(_message, 'What do you need?', lines: 3),
              VButton(
                label: _sending ? 'Sending…' : 'Send',
                dense: true,
                expand: true,
                variant: VButtonVariant.primary,
                onTap: _sending ? null : _sendContact,
              ),
            ],
          ],
        ),
      );
}
