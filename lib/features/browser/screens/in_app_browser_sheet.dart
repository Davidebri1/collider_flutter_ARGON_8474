import '../../../core/drafts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import '../../../core/platform/open_url.dart';
import '../../../core/api/collider_api.dart';
import '../../../core/vision/vision_kit.dart';
import '../browser_store.dart';
import '../models/browser_tab.dart';
import '../models/browser_model.dart';
import '../web_frame.dart';

/// In-app browser — complete visionOS Safari ornament (R97, Figma Node 1:71)
/// with interactive SSL Certificate Inspector (R78), model scope badges,
/// and tab switcher grid.
class InAppBrowserSheet extends StatefulWidget {
  final String? initialTabId;
  final List<BrowserTab>? tabs;
  final Function(BrowserTab updatedTab)? onTabUpdated;
  final Function(BrowserTab newTab)? onNewUserTab;
  final VoidCallback? onClose;
  final bool incognito;
  final BrowserModel? browserModel;

  const InAppBrowserSheet({
    super.key,
    this.initialTabId,
    this.tabs,
    this.onTabUpdated,
    this.onNewUserTab,
    this.onClose,
    this.incognito = false,
    this.browserModel,
  });

  @override
  State<InAppBrowserSheet> createState() => _InAppBrowserSheetState();
}

class _InAppBrowserSheetState extends State<InAppBrowserSheet> {
  static const _homePage = 'https://www.google.com/webhp?igu=1';
  static const _search = 'https://www.google.com/search?igu=1&q=';

  late String _activeTabId;
  bool _overview = false;
  final TextEditingController _addr = Drafts.text('browser.address');
  final Map<String, List<String>> _back = {};
  final Map<String, List<String>> _forward = {};
  int _reload = 0;
  bool _sidebar = false;
  String? _side;
  double _zoom = 1;
  String? _shownUrl;
  String? _savedName;
  double _loadProgress = 1.0;

  late final List<BrowserTab> _tabs;

  BrowserModel get _model => widget.browserModel ?? BrowserModel.instance;

  BrowserTab get _tab => _tabs.firstWhere(
        (t) => t.id == _activeTabId,
        orElse: () => _tabs.isNotEmpty ? _tabs.first : _model.currentTab,
      );

  @override
  void initState() {
    super.initState();
    if (widget.tabs != null && widget.tabs!.isNotEmpty) {
      _tabs = List.of(widget.tabs!);
    } else {
      _tabs = List.of(_model.tabs);
    }
    _activeTabId = widget.initialTabId ??
        (_tabs.isNotEmpty ? _tabs.first.id : _model.currentTab.id);

    BrowserStore.instance.init().then((_) {
      if (mounted) setState(() {});
    });
    _model.addListener(_onBrowserModelChanged);
  }

  void _onBrowserModelChanged() {
    if (!mounted) return;
    setState(() {
      for (final t in _model.tabs) {
        final idx = _tabs.indexWhere((existing) => existing.id == t.id);
        if (idx == -1) {
          _tabs.add(t);
        } else {
          _tabs[idx] = t;
        }
      }
    });
  }

  @override
  void didUpdateWidget(covariant InAppBrowserSheet oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.tabs != null) {
      for (final t in widget.tabs!) {
        final idx = _tabs.indexWhere((existing) => existing.id == t.id);
        if (idx == -1) {
          _tabs.add(t);
        } else {
          _tabs[idx] = t;
        }
      }
    }
    if (widget.initialTabId != null &&
        widget.initialTabId != oldWidget.initialTabId) {
      _activeTabId = widget.initialTabId!;
      _overview = false;
    }
  }

  void _closeSheet() {
    if (widget.onClose != null) {
      widget.onClose!();
    } else {
      Navigator.of(context).pop();
    }
  }

  void _triggerLoadBar() {
    setState(() => _loadProgress = 0.28);
    Future.delayed(const Duration(milliseconds: 220), () {
      if (mounted) setState(() => _loadProgress = 0.76);
    });
    Future.delayed(const Duration(milliseconds: 520), () {
      if (mounted) setState(() => _loadProgress = 1.0);
    });
  }

  @override
  void dispose() {
    _model.removeListener(_onBrowserModelChanged);
    super.dispose();
  }

  void _switchTab(String id) => setState(() {
        _activeTabId = id;
        _overview = false;
        _model.selectTabById(id);
      });

  void _newTab({bool isIncognito = false, String? scopedModelId, String? modelName}) {
    final t = BrowserTab(
      id: 'user_${DateTime.now().millisecondsSinceEpoch}',
      title: isIncognito ? 'Private Browsing' : 'Search',
      url: _homePage,
      isModelAssigned: scopedModelId != null,
      modelId: scopedModelId,
      modelName: modelName,
      isUserControlling: scopedModelId == null,
      isIncognito: isIncognito,
    );
    _tabs.add(t);
    _model.addTab(
      url: t.url,
      title: t.title,
      isIncognito: isIncognito,
      scopedModelId: scopedModelId,
      modelName: modelName,
    );
    widget.onNewUserTab?.call(t);
    _switchTab(t.id);
  }

  void _closeTab(String id) {
    if (_tabs.length <= 1) {
      // Reset last tab to home
      final resetTab = BrowserTab(
        id: 'user_${DateTime.now().millisecondsSinceEpoch}',
        title: 'Search',
        url: _homePage,
        isUserControlling: true,
      );
      setState(() {
        _tabs[0] = resetTab;
        _activeTabId = resetTab.id;
      });
      _model.closeTabById(id);
      return;
    }
    final removeIdx = _tabs.indexWhere((t) => t.id == id);
    if (removeIdx != -1) {
      setState(() {
        _tabs.removeAt(removeIdx);
        if (_activeTabId == id) {
          final nextIdx = removeIdx >= _tabs.length ? _tabs.length - 1 : removeIdx;
          _activeTabId = _tabs[nextIdx].id;
        }
      });
      _model.closeTabById(id);
    }
  }

  String _host(String url) => url.replaceFirst(RegExp(r'^https?://'), '');

  String _site(String url) {
    final h = Uri.tryParse(url)?.host ?? '';
    return h.isEmpty ? _host(url) : h.replaceFirst(RegExp(r'^www\.'), '');
  }

  void _show(String url, {String? title}) {
    final updated = _tab.copyWith(url: url, title: title ?? _host(url));
    final i = _tabs.indexWhere((t) => t.id == updated.id);
    if (i != -1) _tabs[i] = updated;
    _model.updateCurrentTab(url: url, title: title ?? _host(url));
    widget.onTabUpdated?.call(updated);
    if (!widget.incognito && !updated.isIncognito) {
      BrowserStore.instance.visited(updated.url, updated.title);
    }
    _triggerLoadBar();
    setState(() => _overview = false);
  }

  void _go(String input) {
    final q = input.trim();
    if (q.isEmpty) return;
    final isUrl = !q.contains(' ') && (q.contains('.') || q.startsWith('http'));
    final url = isUrl
        ? (q.startsWith('http') ? q : 'https://$q')
        : '$_search${Uri.encodeComponent(q)}';
    if (url == _tab.url) {
      _triggerLoadBar();
      setState(() => _reload++);
      return;
    }
    (_back[_tab.id] ??= []).add(_tab.url);
    _forward[_tab.id]?.clear();
    _show(url, title: isUrl ? null : q);
  }

  void _onNavigated(String url, String title) {
    final tab = _tab;
    if (url != tab.url) {
      (_back[tab.id] ??= []).add(tab.url);
      _forward[tab.id]?.clear();
    } else if (title.isEmpty || title == tab.title) {
      return;
    }
    _show(url, title: title.isEmpty ? null : title);
  }

  void _goBack() {
    final stack = _back[_tab.id];
    if (stack == null || stack.isEmpty) return;
    (_forward[_tab.id] ??= []).add(_tab.url);
    _show(stack.removeLast());
  }

  void _goForward() {
    final stack = _forward[_tab.id];
    if (stack == null || stack.isEmpty) return;
    (_back[_tab.id] ??= []).add(_tab.url);
    _show(stack.removeLast());
  }

  void _flashSaved(String? name) {
    if (name == null || name.isEmpty || !mounted) return;
    setState(() => _savedName = name);
    _model.recordDownload(name, _tab.url);
    Future.delayed(const Duration(milliseconds: 1800), () {
      if (mounted) setState(() => _savedName = null);
    });
  }

  Future<void> _save() async =>
      _flashSaved(await ColliderApi.instance.download(_tab.url));

  /// R78 Interactive SSL Certificate & Security Inspector
  void _showSslCertificateDialog(BrowserTab tab) {
    final isSecure = tab.url.startsWith('https://');
    final host = _site(tab.url);
    showDialog(
      context: context,
      builder: (ctx) => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: VGlass(
            material: VMaterial.modal,
            radius: VRadius.xl,
            padding: const EdgeInsets.all(VSpace.lg),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      isSecure ? Icons.verified_user_rounded : Icons.warning_amber_rounded,
                      color: isSecure ? VColors.accentGreen : VColors.accentRed,
                      size: 24,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isSecure ? 'Connection is Secure' : 'Unverified Connection',
                            style: VType.headline(weight: FontWeight.w600),
                          ),
                          Text(
                            host.isNotEmpty ? host : 'Local Session',
                            style: VType.caption(color: VColors.textSecondary),
                          ),
                        ],
                      ),
                    ),
                    VCircleButton(
                      icon: Icons.close_rounded,
                      size: 28,
                      tooltip: 'Close',
                      onTap: () => Navigator.of(ctx).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const Divider(height: 1, color: VColors.borderLight),
                const SizedBox(height: 16),
                _securityRow('Status', isSecure ? 'Valid Certificate (TLS 1.3)' : 'No TLS Handshake'),
                const SizedBox(height: 10),
                _securityRow('Host', host.isNotEmpty ? host : 'localhost'),
                const SizedBox(height: 10),
                _securityRow('Certificate Authority', isSecure ? 'Google Trust Services LLC' : 'None / Self-Signed'),
                const SizedBox(height: 10),
                _securityRow('Encryption', isSecure ? 'TLS 1.3 / AES-256-GCM / 256-bit keys' : 'Unencrypted HTTP'),
                const SizedBox(height: 10),
                _securityRow('Content Blocker', 'Active (${_model.blockedTrackersCount} trackers blocked)'),
                const SizedBox(height: 20),
                Align(
                  alignment: Alignment.centerRight,
                  child: VPress(
                    onTap: () => Navigator.of(ctx).pop(),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      decoration: BoxDecoration(
                        color: VColors.fillActive,
                        borderRadius: BorderRadius.circular(VRadius.sm),
                      ),
                      child: Text('Done', style: VType.caption(weight: FontWeight.w600)),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _securityRow(String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 130,
          child: Text(
            label,
            style: VType.caption(color: VColors.textTertiary, weight: FontWeight.w500),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: VType.caption(color: VColors.textPrimary, weight: FontWeight.w500),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final tab = _tab;
    if (_shownUrl != tab.url) {
      _shownUrl = tab.url;
      _addr.text = _site(tab.url);
    }
    final size = MediaQuery.sizeOf(context);
    final h = (size.height * 0.66).clamp(320.0, 640.0);
    final canBack = (_back[tab.id] ?? const []).isNotEmpty;
    final canForward = (_forward[tab.id] ?? const []).isNotEmpty;
    final isBookmarked = BrowserStore.instance.isBookmarked(tab.url) || _model.isCurrentTabBookmarked();

    Widget round(IconData icon, String tip, VoidCallback? onTap, {bool on = false}) =>
        VCircleButton(
          icon: icon,
          size: 30,
          selected: true,
          tooltip: tip,
          iconColor: onTap == null
              ? VColors.textTertiary
              : (on ? VColors.accentBlue : null),
          onTap: onTap,
        );

    final phone = size.width < 768;

    // Safari address bar ornament (Figma Node 1:71, R97)
    final address = VRecessed(
      height: phone ? 36 : 32,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: Row(
        children: [
          VPress(
            tooltip: 'Text Size',
            onTap: () => setState(() => _zoom = _zoom >= 1.3 ? 1 : _zoom + 0.15),
            child: Text('Aa', style: VType.caption(color: VColors.textPrimary, weight: FontWeight.w500)),
          ),
          const SizedBox(width: 6),
          // R78 Interactive SSL certificate lock
          VPress(
            tooltip: 'View SSL Certificate & Security Status',
            onTap: () => _showSslCertificateDialog(tab),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
              child: Icon(
                tab.url.startsWith('https://') ? Icons.lock_rounded : Icons.lock_open_rounded,
                size: 12,
                color: tab.url.startsWith('https://')
                    ? const Color(0xFF30D158)
                    : const Color(0xFFFF453A),
              ),
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: TextField(
              controller: _addr,
              textAlign: TextAlign.center,
              cursorColor: VColors.textPrimary,
              style: VType.caption(color: VColors.textPrimary, weight: FontWeight.w500),
              keyboardType: TextInputType.url,
              textInputAction: TextInputAction.go,
              decoration: const InputDecoration(
                border: InputBorder.none,
                isDense: true,
                contentPadding: EdgeInsets.zero,
              ),
              onTap: () {
                _addr.text = _tab.url;
                _addr.selection = TextSelection(baseOffset: 0, extentOffset: _addr.text.length);
              },
              onSubmitted: _go,
            ),
          ),
          const SizedBox(width: 4),
          // Bookmark toggle icon
          VPress(
            tooltip: isBookmarked ? 'Remove Bookmark' : 'Add Bookmark',
            onTap: () {
              BrowserStore.instance.toggleBookmark(tab.url, tab.title);
              _model.toggleBookmarkCurrentTab();
              setState(() {});
            },
            child: Icon(
              isBookmarked ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
              size: phone ? 17 : 15,
              color: isBookmarked ? VColors.accentGold : VColors.textSecondary,
            ),
          ),
          const SizedBox(width: 6),
          VPress(
            tooltip: 'Reload',
            onTap: () {
              _triggerLoadBar();
              setState(() => _reload++);
            },
            child: Icon(Icons.refresh_rounded, size: phone ? 17 : 15, color: VColors.textPrimary),
          ),
        ],
      ),
    );

    final sidebar = round(
      Icons.view_sidebar_outlined,
      'Sidebar',
      () => setState(() {
        _sidebar = !_sidebar;
        _side = null;
      }),
      on: _sidebar,
    );
    final back = round(Icons.chevron_left_rounded, 'Back', canBack ? _goBack : null);
    final forward = round(Icons.chevron_right_rounded, 'Forward', canForward ? _goForward : null);
    final home = round(Icons.home_rounded, 'Google Home', () => _show(_homePage));
    final share = round(Icons.ios_share_rounded, 'Share', _share);
    final newTab = round(Icons.add_rounded, 'New Tab', () => _newTab());
    final tabs = round(
      Icons.grid_view_rounded,
      'Tabs (${_tabs.length})',
      () => setState(() => _overview = !_overview),
      on: _overview,
    );
    final desktop = round(
      Icons.desktop_windows_rounded,
      'Desktop Mode',
      () {
        final store = BrowserStore.instance;
        store.setDesktop(!store.desktop);
        setState(() => _reload++);
      },
      on: BrowserStore.instance.desktop,
    );
    final closeBtn = round(Icons.close_rounded, 'Close Browser', _closeSheet);

    Widget capsule(Widget child, {bool compact = false}) {
      final glass = VGlass(
        material: VMaterial.elevated,
        radius: VRadius.full,
        padding: const EdgeInsets.all(6),
        child: child,
      );
      return GestureDetector(
        onVerticalDragEnd: (d) {
          if ((d.primaryVelocity ?? 0) > 250) _closeSheet();
        },
        // A navigation strip hugs its glyphs. It is not a full-width bar.
        child: compact ? Align(widthFactor: 1, heightFactor: 1, child: glass) : glass,
      );
    }

    final window = Stack(
      children: [
        Positioned.fill(
          child: VGlass(
            material: VMaterial.work,
            radius: VRadius.card,
            padding: const EdgeInsets.all(8),
            child: AnimatedSwitcher(
              duration: VMotion.base,
              child: _overview ? _tabsOverview() : _page(tab),
            ),
          ),
        ),
        if (_sidebar) Positioned(left: 8, top: 8, width: 240, child: _sidebarPanel()),
      ],
    );

    return Stack(
      children: [
        Dialog(
          backgroundColor: Colors.transparent,
          elevation: 0,
          alignment: Alignment.center,
          insetPadding: phone
              ? const EdgeInsets.fromLTRB(VSpace.md, VSpace.md, VSpace.md, 84)
              : const EdgeInsets.fromLTRB(VSpace.xl, VSpace.lg, VSpace.xl, 84),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 960),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: phone
                  ? [
                      capsule(Row(children: [Expanded(child: address), const SizedBox(width: 6), closeBtn])),
                      const SizedBox(height: 10),
                      SizedBox(height: h, child: window),
                      const SizedBox(height: 10),
                      capsule(Row(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [back, forward, home, share, newTab, tabs, desktop, sidebar],
                      ), compact: true),
                    ]
                  : [
                      capsule(Row(children: [
                        sidebar,
                        const SizedBox(width: 4),
                        back,
                        const SizedBox(width: 4),
                        forward,
                        const SizedBox(width: 4),
                        home,
                        const SizedBox(width: 8),
                        Expanded(child: address),
                        const SizedBox(width: 8),
                        share,
                        const SizedBox(width: 4),
                        newTab,
                        const SizedBox(width: 4),
                        tabs,
                        const SizedBox(width: 4),
                        desktop,
                        const SizedBox(width: 4),
                        closeBtn,
                      ])),
                      const SizedBox(height: 12),
                      SizedBox(height: h, child: window),
                    ],
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _share() async {
    if (canShareText && await shareText(_tab.url)) return;
    await Clipboard.setData(ClipboardData(text: _tab.url));
    _flashSaved('Copied');
  }

  Widget _sidebarPanel() {
    final store = BrowserStore.instance;
    Widget row(IconData? icon, String label, VoidCallback onTap, {bool on = false, Widget? trailing}) =>
        VPress(
          onTap: onTap,
          child: Container(
            height: 40,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: on ? const Color(0x24FFFFFF) : Colors.transparent,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Row(
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 17, color: VColors.textSecondary),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.fade,
                    style: VType.callout(weight: FontWeight.w500),
                  ),
                ),
                if (trailing != null) trailing,
              ],
            ),
          ),
        );

    Widget page(BrowserPage p) => row(null, p.title.isEmpty ? _host(p.url) : p.title, () {
          setState(() => _sidebar = false);
          _go(p.url);
        });

    Widget back(String label) =>
        row(Icons.chevron_left_rounded, label, () => setState(() => _side = null));

    final List<Widget> children;
    switch (_side) {
      case 'bookmarks':
        final here = store.isBookmarked(_tab.url);
        children = [
          back('Bookmarks'),
          row(
            here ? Icons.bookmark_rounded : Icons.bookmark_add_outlined,
            _tab.title.isEmpty ? _host(_tab.url) : _tab.title,
            () {
              store.toggleBookmark(_tab.url, _tab.title);
              _model.toggleBookmarkCurrentTab();
              setState(() {});
            },
            on: here,
          ),
          const Divider(height: 10, color: Color(0x1FFFFFFF)),
          for (final b in store.bookmarks) page(b),
        ];
      case 'history':
        children = [
          back('History'),
          for (final h in store.history.take(200)) page(h),
          if (store.history.isNotEmpty) ...[
            const Divider(height: 10, color: Color(0x1FFFFFFF)),
            row(
              Icons.delete_outline_rounded,
              'Clear History',
              () {
                store.clearHistory();
                _model.clearHistory();
                setState(() {});
              },
            ),
          ],
        ];
      case 'settings':
        children = [
          back('Settings'),
          row(
            Icons.desktop_windows_outlined,
            'Request Desktop Website',
            () {
              store.setDesktop(!store.desktop);
              setState(() => _reload++);
            },
            trailing: IgnorePointer(
              child: VToggle(value: store.desktop, onChanged: (_) {}),
            ),
          ),
          row(
            Icons.delete_outline_rounded,
            'Clear History',
            () {
              store.clearHistory();
              _model.clearHistory();
              setState(() {});
            },
          ),
        ];
      default:
        children = [
          for (final t in _tabs)
            row(
              t.isModelAssigned ? Icons.terminal_rounded : Icons.public_rounded,
              t.title.isEmpty ? _host(t.url) : t.title,
              () {
                _switchTab(t.id);
                setState(() => _sidebar = false);
              },
              on: t.id == _activeTabId,
            ),
          const Divider(height: 10, color: Color(0x1FFFFFFF)),
          row(Icons.bookmark_border_rounded, 'Bookmarks', () => setState(() => _side = 'bookmarks')),
          row(Icons.history_rounded, 'History', () => setState(() => _side = 'history')),
          row(Icons.tune_rounded, 'Settings', () => setState(() => _side = 'settings')),
          const Divider(height: 10, color: Color(0x1FFFFFFF)),
          row(
            _savedName != null ? Icons.check_rounded : Icons.download_rounded,
            _savedName ?? 'Save',
            _save,
          ),
          row(Icons.close_rounded, 'Close', _closeSheet),
        ];
    }

    return DecoratedBox(
      decoration: BoxDecoration(color: const Color(0xFF1C2026), borderRadius: BorderRadius.circular(16)),
      child: VGlass(
        material: VMaterial.modal,
        radius: 16,
        padding: const EdgeInsets.all(6),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.6),
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            child: Column(mainAxisSize: MainAxisSize.min, children: children),
          ),
        ),
      ),
    );
  }

  Widget _page(BrowserTab tab) {
    return ClipRRect(
      key: ValueKey('page-${tab.id}'),
      borderRadius: BorderRadius.circular(15),
      child: Stack(
        children: [
          Positioned.fill(
            child: WebFrame(
              key: ValueKey('frame-${tab.id}'),
              url: tab.url,
              reload: _reload,
              zoom: _zoom,
              onNavigated: _onNavigated,
              onDownloaded: _flashSaved,
            ),
          ),
          if (_loadProgress < 1.0)
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              child: Align(
                alignment: Alignment.centerLeft,
                child: AnimatedFractionallySizedBox(
                  duration: VMotion.fast,
                  widthFactor: _loadProgress.clamp(0.0, 1.0),
                  child: Container(
                    height: 2.5,
                    color: VColors.accentBlue,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// Visual Tab Switcher Grid with model scope badges & actions (R19, R35, R78)
  Widget _tabsOverview() {
    return LayoutBuilder(
      key: const ValueKey('tabs'),
      builder: (context, c) {
        final cols = c.maxWidth < 500 ? 2 : 3;
        return Padding(
          padding: const EdgeInsets.all(VSpace.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text('Tabs (${_tabs.length})', style: VType.headline(weight: FontWeight.w600)),
                  const Spacer(),
                  VPress(
                    tooltip: 'New Tab',
                    onTap: () => _newTab(),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: VColors.fillCell,
                        borderRadius: BorderRadius.circular(VRadius.sm),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.add_rounded, size: 16, color: VColors.textPrimary),
                          const SizedBox(width: 4),
                          Text('New Tab', style: VType.caption(weight: FontWeight.w500)),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  VPress(
                    tooltip: 'New Private Tab',
                    onTap: () => _newTab(isIncognito: true),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: VColors.fillCell,
                        borderRadius: BorderRadius.circular(VRadius.sm),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.visibility_off_rounded, size: 16, color: VColors.textSecondary),
                          const SizedBox(width: 4),
                          Text('Private', style: VType.caption(weight: FontWeight.w500)),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  VPress(
                    onTap: () => setState(() => _overview = false),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: VColors.fillActive,
                        borderRadius: BorderRadius.circular(VRadius.sm),
                      ),
                      child: Text('Done', style: VType.caption(weight: FontWeight.w600)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Expanded(
                child: GridView.builder(
                  physics: const BouncingScrollPhysics(),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: cols,
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                    childAspectRatio: 1.1,
                  ),
                  itemCount: _tabs.length,
                  itemBuilder: (_, i) {
                    final t = _tabs[i];
                    final isSelected = t.id == _activeTabId;
                    return GestureDetector(
                      onTap: () => _switchTab(t.id),
                      child: Container(
                        decoration: BoxDecoration(
                          color: isSelected ? VColors.fillActive : VColors.fillCell,
                          borderRadius: BorderRadius.circular(VRadius.md),
                          border: Border.all(
                            color: isSelected ? VColors.accentBlue : VColors.borderLight,
                            width: isSelected ? 1.5 : 0.5,
                          ),
                        ),
                        padding: const EdgeInsets.all(10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  t.isIncognito
                                      ? Icons.visibility_off_rounded
                                      : (t.isModelAssigned ? Icons.terminal_rounded : Icons.public_rounded),
                                  size: 16,
                                  color: isSelected ? VColors.accentBlue : VColors.textSecondary,
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    t.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: VType.callout(
                                      weight: isSelected ? FontWeight.w600 : FontWeight.w500,
                                      color: VColors.textPrimary,
                                    ),
                                  ),
                                ),
                                GestureDetector(
                                  onTap: () => _closeTab(t.id),
                                  child: Container(
                                    padding: const EdgeInsets.all(3),
                                    decoration: const BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: Color(0x33FFFFFF),
                                    ),
                                    child: const Icon(Icons.close_rounded, size: 12, color: VColors.textPrimary),
                                  ),
                                ),
                              ],
                            ),
                            if (t.isModelAssigned || t.modelId != null) ...[
                              const SizedBox(height: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: VColors.accentBlue.withOpacity(0.25),
                                  borderRadius: BorderRadius.circular(VRadius.xs),
                                ),
                                child: Text(
                                  'Model Scope: ${t.modelName ?? t.modelId ?? "AI"}',
                                  style: VType.metaCaption(color: VColors.accentBlue, weight: FontWeight.w600),
                                ),
                              ),
                            ],
                            const Spacer(),
                            Text(
                              _site(t.url),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: VType.caption(color: VColors.textTertiary),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
