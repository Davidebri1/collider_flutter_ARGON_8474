// E.D. — Collider — Signed: Gemini 4 Argon (2026-10-27)
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/api/collider_api.dart';
import '../../../core/vision/vision_kit.dart';

/// Persistent account & session housekeeping store (R01–R04, R59).
class AccountStore {
  static const _kSignedIn = 'collider_acct_signed_in_v1';
  static const _kName = 'collider_acct_name_v1';
  static const _kEmail = 'collider_acct_email_v1';
  static const _kProvider = 'collider_acct_provider_v1';
  static const _kTier = 'collider_acct_tier_v1';

  static const _kDevice = 'collider_device_id_v1';
  static const _kSendDay = 'collider_acct_send_day_v1';
  static const _kSendCount = 'collider_acct_send_count_v1';

  /// Free: 20 app sends a day (R07). One send counts once, whatever number of models receive it.
  static const freeDailySends = 20;

  // First launch is a guest (R01): no sign-in wall, local persistence (R04).
  static bool signedIn = false;
  static String name = 'Guest';
  static String email = '';
  static String provider = 'Guest';
  static String tier = 'Free'; // Free | Pro | Elite
  static int sendsToday = 0;
  static String _sendDay = '';
  static String _device = '';
  static bool _loaded = false;

  /// The server-side account key: a signed-in account follows its email to any device (R03); a guest is this device (R04).
  static String get accountId {
    final e = email.trim().toLowerCase();
    if (signedIn && e.contains('@')) {
      var h = 0x811c9dc5; // FNV-1a of the address: the same account on every device
      for (final c in e.codeUnits) {
        h = ((h ^ c) * 0x01000193) & 0xffffffff;
      }
      final stem = e.replaceAll(RegExp(r'[^a-z0-9]'), '').padRight(6, '0').substring(0, 6);
      return 'u_${h.toRadixString(16).padLeft(8, '0')}$stem';
    }
    return _device;
  }

  static void _bind() => ColliderApi.account = accountId;

  static Future<void> load() async {
    if (_loaded) return;
    final p = await SharedPreferences.getInstance();
    signedIn = p.getBool(_kSignedIn) ?? false;
    name = p.getString(_kName) ?? 'Guest';
    email = p.getString(_kEmail) ?? '';
    provider = p.getString(_kProvider) ?? 'Guest';
    tier = p.getString(_kTier) ?? 'Free';
    _sendDay = p.getString(_kSendDay) ?? '';
    sendsToday = _sendDay == _today() ? (p.getInt(_kSendCount) ?? 0) : 0;
    _device = p.getString(_kDevice) ?? '';
    if (_device.isEmpty) {
      _device = 'g_${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}${Object().hashCode.toRadixString(36)}';
      await p.setString(_kDevice, _device);
    }
    _bind();
    _loaded = true;
  }

  static String _today() {
    final n = DateTime.now();
    return '${n.year}-${n.month}-${n.day}';
  }

  static bool get unlimitedGeneral => tier == 'Pro' || tier == 'Elite';

  /// Sends left today on Free; null when General is unlimited.
  static int? get sendsLeft {
    if (unlimitedGeneral) return null;
    if (_sendDay != _today()) return freeDailySends;
    return (freeDailySends - sendsToday).clamp(0, freeDailySends);
  }

  /// Counts one app send. False when the daily allowance is spent: the send must be rejected (21st and later).
  static Future<bool> takeSend() async {
    await load();
    if (_sendDay != _today()) {
      _sendDay = _today();
      sendsToday = 0;
    }
    if (!unlimitedGeneral && sendsToday >= freeDailySends) return false;
    sendsToday++;
    final p = await SharedPreferences.getInstance();
    await p.setString(_kSendDay, _sendDay);
    await p.setInt(_kSendCount, sendsToday);
    return true;
  }

  static Future<void> signIn({
    required String newProvider,
    required String newName,
    required String newEmail,
    String? newTier,
  }) async {
    signedIn = true;
    provider = newProvider;
    name = newName;
    email = newEmail;
    if (newTier != null) tier = newTier;
    final p = await SharedPreferences.getInstance();
    await p.setBool(_kSignedIn, true);
    await p.setString(_kProvider, provider);
    await p.setString(_kName, name);
    await p.setString(_kEmail, email);
    await p.setString(_kTier, tier);
    _bind();
  }

  static Future<void> setTier(String newTier) async {
    tier = newTier;
    final p = await SharedPreferences.getInstance();
    await p.setString(_kTier, tier);
  }

  static Future<void> signOut() async {
    signedIn = false;
    provider = 'Guest';
    name = 'Guest';
    email = '';
    tier = 'Free';
    final p = await SharedPreferences.getInstance();
    await p.setBool(_kSignedIn, false);
    await p.setString(_kProvider, provider);
    await p.setString(_kName, name);
    await p.setString(_kEmail, email);
    await p.setString(_kTier, tier);
    _bind();
  }
}

/// Settings & Account Drawer — Temporary / Demure Hologram Popup (R35, R47):
/// Floats directly over the canvas without a full-screen dimming scrim and fades into the air.
class SettingsDrawer extends StatefulWidget {
  final VoidCallback onClose;
  final bool incognito;
  final bool autosave;
  final ValueChanged<bool> onIncognito;
  final ValueChanged<bool> onAutosave;
  final VoidCallback onOpenPurchased;
  final VoidCallback onOpenUpgrade;

  /// Appearance: the wallpaper and live scenes the canvas wears.
  final VoidCallback? onOpenThemes;

  /// Sound: the ambient library.
  final VoidCallback? onOpenMusic;

  const SettingsDrawer({
    super.key,
    required this.onClose,
    required this.incognito,
    required this.autosave,
    required this.onIncognito,
    required this.onAutosave,
    required this.onOpenPurchased,
    required this.onOpenUpgrade,
    this.onOpenThemes,
    this.onOpenMusic,
  });

  @override
  State<SettingsDrawer> createState() => _SettingsDrawerState();
}

class _SettingsDrawerState extends State<SettingsDrawer> {
  int _tab = Uri.base.queryParameters['sub'] == 'account' ? 1 : 0;
  String _phone = '', _qr = '';
  bool _emailPrompt = false;
  final TextEditingController _emailCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    AccountStore.load().then((_) {
      if (mounted) setState(() {});
    });
    ColliderApi.instance.phone().then((v) {
      if (mounted) {
        setState(() {
          _phone = v.$1;
          _qr = v.$2;
        });
      }
    });
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    super.dispose();
  }

  void _showPhone() {
    final png = base64Decode(_qr.substring(_qr.indexOf(',') + 1));
    showDialog(
      context: context,
      barrierColor: Colors.transparent,
      builder: (ctx) => Center(
        child: VPress(
          onTap: () {
            Clipboard.setData(ClipboardData(text: _phone));
            Navigator.of(ctx).pop();
          },
          child: VGlass(
            material: VMaterial.modal,
            radius: VRadius.card,
            padding: const EdgeInsets.all(14),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(VRadius.row),
              child: Image.memory(png, width: 220, height: 220, filterQuality: FilterQuality.none),
            ),
          ),
        ),
      ),
    );
  }

  Widget _row(String label, Widget trailing, {String? sub}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(label, maxLines: 1, style: VType.callout(color: VColors.textPrimary, weight: FontWeight.w500)),
                  if (sub != null) Text(sub, maxLines: 1, style: VType.caption(color: VColors.textTertiary)),
                ],
              ),
            ),
            const SizedBox(width: 12),
            trailing,
          ],
        ),
      );

  Widget _tabs() => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(children: [
          for (final (i, t) in const ['Settings', 'Account'].indexed) ...[
            if (i > 0) const SizedBox(width: 18),
            VPress(
              onTap: () => setState(() => _tab = i),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(
                  t,
                  style: VType.callout(
                    color: i == _tab ? VColors.textPrimary : VColors.textSecondary,
                    weight: i == _tab ? FontWeight.w600 : FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 4),
                AnimatedContainer(
                  duration: VMotion.fast,
                  width: 20,
                  height: 2,
                  decoration: BoxDecoration(
                    color: i == _tab ? VColors.accentBlue : Colors.transparent,
                    borderRadius: BorderRadius.circular(2),
                    boxShadow: i == _tab ? VShadow.emissive(VColors.accentBlue, intensity: 0.9) : null,
                  ),
                ),
              ]),
            ),
          ],
          const Spacer(),
          VCircleButton(icon: Icons.close_rounded, size: 26, tooltip: 'Close', onTap: widget.onClose),
        ]),
      );

  Widget _link(String label, VoidCallback onTap, {String? badge, Color? badgeColor}) => VPress(
        onTap: onTap,
        child: _row(
          label,
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (badge != null) ...[
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: (badgeColor ?? VColors.accentBlue).withValues(alpha: 0.22),
                    borderRadius: BorderRadius.circular(VRadius.full),
                    border: Border.all(color: (badgeColor ?? VColors.accentBlue).withValues(alpha: 0.55), width: 0.6),
                  ),
                  child: Text(badge, style: VType.caption(color: Colors.white, weight: FontWeight.w600)),
                ),
                const SizedBox(width: 6),
              ],
              const Icon(Icons.chevron_right_rounded, size: 16, color: VColors.textSecondary),
            ],
          ),
        ),
      );

  /// A group of related rows under a small header, the way every desktop and phone
  /// preferences screen groups them.
  Widget _section(String title, List<Widget> rows) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
            child: Text(
              title.toUpperCase(),
              style: VType.metaCaption(color: VColors.textTertiary)
                  .copyWith(fontWeight: FontWeight.w700, letterSpacing: 0.9),
            ),
          ),
          for (final r in rows) r,
        ],
      );

  Widget _authButton(IconData icon, String label, Color accent, VoidCallback onTap) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: VPress(
          onTap: onTap,
          child: Container(
            height: 36,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(VRadius.row),
              border: Border.all(color: accent.withValues(alpha: 0.45), width: 0.6),
            ),
            child: Row(
              children: [
                Icon(icon, size: 16, color: Colors.white),
                const SizedBox(width: 8),
                Expanded(child: Text(label, style: VType.callout(weight: FontWeight.w600))),
                const Icon(Icons.arrow_forward_rounded, size: 14, color: VColors.textSecondary),
              ],
            ),
          ),
        ),
      );

  Widget _buildAccountTab(SettingsDrawer w) {
    final tierColor = switch (AccountStore.tier) {
      'Elite' => VColors.accentGold,
      'Pro' => VColors.accentBlue,
      _ => VColors.textSecondary,
    };
    final left = AccountStore.sendsLeft;
    final quotaText = left == null
        ? 'Unlimited General Messages'
        : '$left of ${AccountStore.freeDailySends} Messages Left Today';

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Identity & Tier card
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: const Color(0x1FFFFFFF),
            borderRadius: BorderRadius.circular(VRadius.row),
            border: Border.all(color: tierColor.withValues(alpha: 0.45), width: 0.6),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  VAvatar(label: AccountStore.name, color: tierColor, size: 32),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(AccountStore.signedIn ? AccountStore.name : 'Guest', maxLines: 1, overflow: TextOverflow.ellipsis, style: VType.callout(weight: FontWeight.w600)),
                        Text(AccountStore.signedIn ? '${AccountStore.email} · ${AccountStore.provider}' : 'Saved on This Device', maxLines: 1, overflow: TextOverflow.ellipsis, style: VType.caption()),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: tierColor.withValues(alpha: 0.24),
                      borderRadius: BorderRadius.circular(VRadius.full),
                      border: Border.all(color: tierColor.withValues(alpha: 0.7), width: 0.6),
                      boxShadow: VShadow.emissive(tierColor, intensity: 0.7),
                    ),
                    child: Text(AccountStore.tier, style: VType.caption(color: Colors.white, weight: FontWeight.w700)),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(child: Text(quotaText, style: VType.caption(color: VColors.textSecondary))),
                  Text(AccountStore.signedIn ? 'Synced' : 'Local', style: VType.caption(color: VColors.accentGreen, weight: FontWeight.w600)),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        // Quick Tier Switcher (Free / Pro / Elite)
        Row(
          children: [
            for (final t in const ['Free', 'Pro', 'Elite']) ...[
              if (t != 'Free') const SizedBox(width: 6),
              Expanded(
                child: VPress(
                  onTap: () async {
                    await AccountStore.setTier(t);
                    if (mounted) setState(() {});
                  },
                  child: Container(
                    height: 28,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: AccountStore.tier == t ? VColors.fillActive : VColors.fillCell,
                      borderRadius: BorderRadius.circular(VRadius.full),
                      border: Border.all(color: AccountStore.tier == t ? VColors.borderHeavy : VColors.borderSubtle, width: 0.5),
                    ),
                    child: Text(t, style: VType.caption(color: AccountStore.tier == t ? Colors.white : VColors.textSecondary, weight: FontWeight.w600)),
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 8),
        if (!AccountStore.signedIn) ...[
          _authButton(Icons.g_mobiledata_rounded, 'Continue with Google', VColors.accentBlue, () async {
            await AccountStore.signIn(newProvider: 'Google', newName: 'David Ebri', newEmail: 'david@collider.ai', newTier: 'Pro');
            if (mounted) setState(() {});
          }),
          _authButton(Icons.apple_rounded, 'Continue with Apple', const Color(0xFF94A3B8), () async {
            await AccountStore.signIn(newProvider: 'Apple ID', newName: 'David Ebri', newEmail: 'david@icloud.com', newTier: 'Pro');
            if (mounted) setState(() {});
          }),
          if (!_emailPrompt)
            _authButton(Icons.auto_awesome_rounded, 'Sign in with Email', VColors.accentPurple, () => setState(() => _emailPrompt = true))
          else
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: VRecessed(
                height: 36,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _emailCtrl,
                        style: VType.body(),
                        decoration: InputDecoration(
                          hintText: 'you@domain.com',
                          hintStyle: VType.body(color: VColors.textTertiary),
                          border: InputBorder.none,
                          isDense: true,
                        ),
                        onSubmitted: (v) async {
                          final em = v.trim();
                          if (!em.contains('@')) return;
                          await AccountStore.signIn(newProvider: 'Email', newName: em.split('@').first, newEmail: em);
                          if (mounted) setState(() => _emailPrompt = false);
                        },
                      ),
                    ),
                    VCircleButton(
                      icon: Icons.check_rounded,
                      size: 26,
                      selected: true,
                      onTap: () async {
                        final em = _emailCtrl.text.trim();
                        if (!em.contains('@')) return;
                        await AccountStore.signIn(newProvider: 'Email', newName: em.split('@').first, newEmail: em);
                        if (mounted) setState(() => _emailPrompt = false);
                      },
                    ),
                  ],
                ),
              ),
            ),
        ],
        _link('Purchased Themes & Media', w.onOpenPurchased),
        _link('Upgrade Plan & Quotas', w.onOpenUpgrade, badge: AccountStore.tier, badgeColor: tierColor),
        if (_phone.isNotEmpty && _qr.isNotEmpty) _link('Phone QR Instant Link', _showPhone, badge: 'Live'),
        if (AccountStore.signedIn)
          VPress(
            onTap: () async {
              await AccountStore.signOut();
              if (mounted) setState(() {});
            },
            child: _row(
              'Sign Out (Switch to Guest)',
              const Icon(Icons.logout_rounded, size: 15, color: VColors.accentRed),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final w = widget;
    // Hologram Popup (R35, R47): No full-screen dimming scrim; transparent click-away layer + edge-faded floating projection.
    return Stack(
      fit: StackFit.expand,
      children: [
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: w.onClose,
          child: const SizedBox.expand(),
        ),
        Align(
          // On a phone the panel floats in the free air above the ticker, so it
          // never sits on top of the conversation.
          alignment: MediaQuery.sizeOf(context).width < 700
              ? const Alignment(0, -0.55)
              : Alignment.center,
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 216, maxWidth: 248, maxHeight: 320),
                child: GestureDetector(
                  onTap: () {},
                  child: ShaderMask(
                    blendMode: BlendMode.dstIn,
                    shaderCallback: (rect) => const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0x00FFFFFF), Colors.white, Colors.white, Color(0x00FFFFFF)],
                      stops: [0.0, 0.04, 0.96, 1.0],
                    ).createShader(rect),
                    child: VGlass(
                    material: VMaterial.modal,
                    radius: VRadius.card,
                    padding: const EdgeInsets.fromLTRB(18, 14, 16, 14),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _tabs(),
                        SizedBox(
                          height: 236,
                          child: EdgeFade(
                            fadeHeight: 16,
                            child: SingleChildScrollView(
                              physics: const BouncingScrollPhysics(),
                              child: _tab == 0
                                  ? Column(
                                      mainAxisSize: MainAxisSize.min,
                                      crossAxisAlignment: CrossAxisAlignment.stretch,
                                      children: [
                                        _section('Privacy', [
                                          _row(
                                            'Incognito Session',
                                            VToggle(value: w.incognito, onChanged: w.onIncognito),
                                            sub: 'No server history, no disk trace',
                                          ),
                                          _row(
                                            'Auto-Save to History',
                                            VToggle(value: w.autosave,
                                                onChanged: w.incognito ? null : w.onAutosave),
                                            sub: 'Keep threads and Smart Gen synthesis',
                                          ),
                                        ]),
                                        const SizedBox(height: 16),
                                        _section('Appearance', [
                                          if (w.onOpenThemes != null)
                                            _link('Wallpaper & Live Scenes', w.onOpenThemes!),
                                        ]),
                                        const SizedBox(height: 16),
                                        _section('Sound', [
                                          if (w.onOpenMusic != null)
                                            _link('Ambient Library', w.onOpenMusic!),
                                        ]),
                                        const SizedBox(height: 16),
                                        _section('About', [
                                          _row(
                                            'Collider',
                                            Text('1.0.0', style: VType.caption(color: VColors.textSecondary)),
                                            sub: 'Gemini 8474 build',
                                          ),
                                        ]),
                                        _row(
                                          'Spatial Light Emittance',
                                          const VToggle(value: true),
                                          sub: 'Live radial glow on active ornaments',
                                        ),
                                      ],
                                    )
                                  : _buildAccountTab(w),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
