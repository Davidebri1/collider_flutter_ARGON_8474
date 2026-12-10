import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/api/collider_api.dart';
import '../../../core/drafts.dart';
import '../../../core/lifecycle/surface_lifecycle.dart';
import '../../../core/ui/failure_bus.dart';
import '../../../core/vision/vision_kit.dart';
import '../../../core/vision/work_surface.dart';
import '../../media/generations_pane.dart' show BreathingTile;

/// Discover Market — Images-only visual inspiration & remix workflow (PRD R28 & R56):
/// 1. Featured Pictures Row (native resolution)
/// 2. Title-Cased Labeled Looks Row
/// 3. Two-Column Feed of Made Images (including user remixes stored back in the feed)
/// 4. Clicking any image opens its Recipe & Remix Inspector (Like, Remix into feed,
///    Save to Library, Use as Context, Use as Source, and Similar Images).
class MarketScreen extends StatefulWidget {
  final VoidCallback onClose;
  final String view; // 'discover' or 'gallery'
  final ValueChanged<String> onCreate;
  final ValueChanged<String> onRemix;

  const MarketScreen({
    super.key,
    required this.onClose,
    required this.onCreate,
    required this.onRemix,
    this.view = 'discover',
  });

  @override
  State<MarketScreen> createState() => _MarketScreenState();
}

class _Item {
  final String id;
  final String title;
  final String prompt;
  final String look;
  final String model;
  final String seed;
  final String url;
  final double aspect;
  final String? fileRef;
  final bool featured;
  final int baseLikes;
  final bool isRemix;

  const _Item({
    required this.id,
    required this.title,
    required this.prompt,
    required this.look,
    required this.model,
    required this.seed,
    required this.url,
    required this.aspect,
    this.fileRef,
    this.featured = false,
    this.baseLikes = 18,
    this.isRemix = false,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'prompt': prompt,
        'look': look,
        'model': model,
        'seed': seed,
        'url': url,
        'aspect': aspect,
        'fileRef': fileRef,
        'baseLikes': baseLikes,
        'isRemix': isRemix,
      };

  static _Item fromJson(Map<String, dynamic> m) => _Item(
        id: '${m['id'] ?? ''}',
        title: '${m['title'] ?? ''}',
        prompt: '${m['prompt'] ?? ''}',
        look: '${m['look'] ?? 'Cinematic'}',
        model: '${m['model'] ?? 'FLUX.2 Pro'}',
        seed: '${m['seed'] ?? '402918'}',
        url: '${m['url'] ?? ''}',
        aspect: (m['aspect'] is num) ? (m['aspect'] as num).toDouble() : 3 / 4,
        fileRef: m['fileRef'] as String?,
        baseLikes: (m['baseLikes'] is num) ? (m['baseLikes'] as num).toInt() : 1,
        isRemix: m['isRemix'] == true,
      );
}

const List<String> _labeledLooks = [
  'All',
  'Cinematic',
  'Architectural',
  'Iridescent Glass',
  'Bioluminescent',
  'Editorial Art',
];

const List<_Item> _curatedShowcase = [
  _Item(
    id: 'dm_01',
    title: 'Architectural Glass Pavilion at Dusk',
    prompt: 'Minimalist cantilevered glass pavilion suspended above calm obsidian water at dusk, warm volumetric amber interior light, architectural photography, 35mm f/1.8',
    look: 'Architectural',
    model: 'FLUX.2 Pro',
    seed: '847291',
    url: 'https://images.unsplash.com/photo-1600585154340-be6161a56a0c?auto=format&fit=crop&w=2400&q=100',
    aspect: 3 / 4,
    featured: true,
    baseLikes: 142,
  ),
  _Item(
    id: 'dm_02',
    title: 'Iridescent Fluid Refraction Study',
    prompt: 'Sculptural translucent glass ribbons refracting cyan and violet caustics on matte graphite studio sweep, macro optical dispersion, physically accurate glass shader',
    look: 'Iridescent Glass',
    model: 'FLUX.2 Dev',
    seed: '519044',
    url: 'https://images.unsplash.com/photo-1618005182384-a83a8bd57fbe?auto=format&fit=crop&w=2400&q=100',
    aspect: 3 / 4,
    featured: true,
    baseLikes: 118,
  ),
  _Item(
    id: 'dm_04',
    title: 'Bioluminescent Deep Sea Jellyfish',
    prompt: 'Translucent deep ocean medusa glowing with cyan and emerald bioluminescence in abyssal water, fine particulate bokeh, National Geographic underwater lens',
    look: 'Bioluminescent',
    model: 'Seedream 5.0',
    seed: '293847',
    url: 'https://images.unsplash.com/photo-1544551763-46a013bb70d5?auto=format&fit=crop&w=2400&q=100',
    aspect: 3 / 4,
    featured: true,
    baseLikes: 96,
  ),
  _Item(
    id: 'dm_03',
    title: 'Minimalist Ceramic Vessel Composition',
    prompt: 'Hand-thrown stoneware vessels on travertine plinth bathed in soft oblique morning sunlight, quiet shadow gradients, Japanese editorial still life',
    look: 'Editorial Art',
    model: 'Seedream 5.0',
    seed: '772103',
    url: 'https://images.unsplash.com/photo-1578749556568-bc2c40e68b61?auto=format&fit=crop&w=2400&q=100',
    aspect: 3 / 4,
    featured: true,
    baseLikes: 84,
  ),
  _Item(
    id: 'dm_06',
    title: 'Prismatic Light Dispersion on Obsidian',
    prompt: 'Crystal prism splitting studio spotlight into spectral cyan, amber, and magenta waves over dark basalt stone, macro 85mm shallow depth of field',
    look: 'Iridescent Glass',
    model: 'FLUX.2 Dev',
    seed: '661920',
    url: 'https://images.unsplash.com/photo-1550684848-fac1c5b4e853?auto=format&fit=crop&w=2400&q=100',
    aspect: 3 / 4,
    baseLikes: 77,
  ),
  _Item(
    id: 'dm_07',
    title: 'Macro Crystalline Mineral Formation',
    prompt: 'Translucent quartz and tourmaline mineral cluster lit from behind with cool alpine rim light, razor-sharp crystal facets',
    look: 'Cinematic',
    model: 'FLUX.2 Pro',
    seed: '910382',
    url: 'https://images.unsplash.com/photo-1518709268805-4e9042af9f23?auto=format&fit=crop&w=2400&q=100',
    aspect: 3 / 4,
    baseLikes: 69,
  ),
  _Item(
    id: 'dm_08',
    title: 'Kinetic Light Sculpture in Dark Studio',
    prompt: 'Suspended neon-cyan anodized ring casting soft specular glow across dark concrete floor, long-exposure architectural installation',
    look: 'Cinematic',
    model: 'FLUX.2 Pro',
    seed: '118294',
    url: 'https://images.unsplash.com/photo-1508739773434-c26b3d09e071?auto=format&fit=crop&w=2400&q=100',
    aspect: 3 / 4,
    baseLikes: 93,
  ),
  _Item(
    id: 'dm_09',
    title: 'Aerial Glacial River Delta Patterns',
    prompt: 'High-altitude drone overhead view of braided glacial river silt in turquoise and slate mineral hues, crisp medium-format detail',
    look: 'Cinematic',
    model: 'Seedream 5.0',
    seed: '384712',
    url: 'https://images.unsplash.com/photo-1464822759023-fed622ff2c3b?auto=format&fit=crop&w=2400&q=100',
    aspect: 3 / 4,
    baseLikes: 105,
  ),
  _Item(
    id: 'dm_10',
    title: 'Anodized Titanium Industrial Concept',
    prompt: 'Precision-milled dark titanium spatial chassis with micro-chamfered specular rim highlight on dark velvet backdrop, industrial design render',
    look: 'Architectural',
    model: 'FLUX.2 Pro',
    seed: '551092',
    url: 'https://images.unsplash.com/photo-1518770660439-4636190af475?auto=format&fit=crop&w=2400&q=100',
    aspect: 3 / 4,
    baseLikes: 64,
  ),
  _Item(
    id: 'dm_11',
    title: 'Sculpted Marble Portico Shadows',
    prompt: 'Colossal travertine arches casting crisp afternoon shadows across sunken courtyard water mirror, serene brutalist geometry',
    look: 'Architectural',
    model: 'Seedream 5.0',
    seed: '449281',
    url: 'https://images.unsplash.com/photo-1513519245088-0e12902e5a38?auto=format&fit=crop&w=2400&q=100',
    aspect: 3 / 4,
    baseLikes: 72,
  ),
  _Item(
    id: 'dm_12',
    title: 'Chromatic Glass Sphere Caustics',
    prompt: 'Optical glass sphere resting on brushed aluminum desk dispersing rainbow caustic filaments in moody studio lighting',
    look: 'Iridescent Glass',
    model: 'FLUX.2 Dev',
    seed: '883019',
    url: 'https://images.unsplash.com/photo-1509198397868-475647b2a1e5?auto=format&fit=crop&w=2400&q=100',
    aspect: 3 / 4,
    baseLikes: 88,
  ),
];

class _MarketScreenState extends State<MarketScreen> {
  static const _savedKey = 'market_saved_v1';
  static const _likedKey = 'market_liked_v1';
  static const _remixesKey = 'market_remixes_v1';
  static final Set<String> _savedCache = {'dm_01', 'dm_02'};
  static final Set<String> _likedCache = {'dm_01'};
  static final List<_Item> _remixCache = [];
  static bool _prefsLoaded = false;

  final Set<String> _saved = {..._savedCache};
  final Set<String> _liked = {..._likedCache};
  final List<_Item> _remixes = [..._remixCache];
  List<Creation> _made = const [];
  Timer? _poll;
  final _text = Drafts.text('discover');
  String _selectedLook = 'All';

  @override
  void initState() {
    super.initState();
    SurfaceLifecycle.active.addListener(_onSurfaceChanged);
    _refresh();
    if (!_prefsLoaded) {
      SharedPreferences.getInstance().then((p) {
        final storedSaved = p.getStringList(_savedKey);
        if (storedSaved != null && storedSaved.isNotEmpty) {
          _savedCache
            ..clear()
            ..addAll(storedSaved);
        }
        final storedLiked = p.getStringList(_likedKey);
        if (storedLiked != null) {
          _likedCache
            ..clear()
            ..addAll(storedLiked);
        }
        final rawRemixes = p.getString(_remixesKey);
        if (rawRemixes != null && rawRemixes.isNotEmpty) {
          try {
            final list = jsonDecode(rawRemixes) as List;
            _remixCache
              ..clear()
              ..addAll(list.map((e) => _Item.fromJson(Map<String, dynamic>.from(e as Map))));
          } catch (e) {
            // The remixes stay unavailable, so the shelf says why instead of
            // showing an empty shelf.
            FailureBus.instance.report(
              id: 'market.remixes.load',
              title: 'Your saved remixes could not be loaded',
              detail: shortFailureDetail(e),
              source: 'Discover Market',
            );
          }
        }
        _prefsLoaded = true;
        if (mounted) {
          setState(() {
            _saved
              ..clear()
              ..addAll(_savedCache);
            _liked
              ..clear()
              ..addAll(_likedCache);
            _remixes
              ..clear()
              ..addAll(_remixCache);
          });
        }
      });
    }
  }

  void _onSurfaceChanged() {
    if (SurfaceLifecycle.active.value == 'market') {
      _refresh();
      return;
    }
    _poll?.cancel();
    _poll = null;
  }

  @override
  void dispose() {
    SurfaceLifecycle.active.removeListener(_onSurfaceChanged);
    _poll?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    final list = await ColliderApi.instance.creations();
    if (!mounted) return;
    setState(() => _made = list);
    _poll?.cancel();
    if (list.any((c) => c.making)) _poll = Timer(const Duration(seconds: 3), _refresh);
  }

  List<_Item> get _allItems {
    final api = ColliderApi.instance;
    return [
      ..._remixes,
      for (final c in _made)
        if (c.kind == 'image' && c.status == 'done')
          for (final m in c.media)
            if (m['kind'] != 'video')
              _Item(
                id: 'c:${m['name']}',
                title: c.text.isNotEmpty ? c.text : '${m['name']}',
                prompt: c.text.isNotEmpty ? c.text : '${m['name']}',
                look: 'Cinematic',
                model: c.label.isNotEmpty ? c.label : 'FLUX.2',
                seed: '991042',
                url: api.fileUrl(ColliderFile('${m['name']}', 'generated', 0, DateTime.now(), 'image', '${m['url']}')),
                aspect: (m['width'] is num && m['height'] is num && (m['height'] as num) > 0)
                    ? (m['width'] as num) / (m['height'] as num)
                    : 3 / 4,
                fileRef: 'generated/${m['name']}',
                featured: true,
              ),
      ..._curatedShowcase,
    ];
  }

  List<_Item> get _items {
    final all = _allItems;
    final byView = widget.view == 'gallery' ? [for (final i in all) if (_saved.contains(i.id)) i] : all;
    if (_selectedLook == 'All') return byView;
    return [for (final i in byView) if (i.look == _selectedLook) i];
  }

  Future<void> _toggleSaveId(String id) async {
    setState(() {
      if (_saved.contains(id)) {
        _saved.remove(id);
        _savedCache.remove(id);
      } else {
        _saved.add(id);
        _savedCache.add(id);
      }
    });
    (await SharedPreferences.getInstance()).setStringList(_savedKey, _saved.toList()..sort());
  }

  Future<void> _toggleLikeId(String id) async {
    setState(() {
      if (_liked.contains(id)) {
        _liked.remove(id);
        _likedCache.remove(id);
      } else {
        _liked.add(id);
        _likedCache.add(id);
      }
    });
    (await SharedPreferences.getInstance()).setStringList(_likedKey, _liked.toList()..sort());
  }

  Future<void> _addRemixToFeed(_Item source, String remixPrompt) async {
    final now = DateTime.now();
    final p = remixPrompt.trim().isNotEmpty ? remixPrompt.trim() : source.prompt;
    final created = _Item(
      id: 'remix_${now.microsecondsSinceEpoch}',
      title: 'Remix: ${source.title}',
      prompt: p,
      look: source.look,
      model: source.model,
      seed: '${(now.millisecondsSinceEpoch % 899999) + 100000}',
      url: source.url,
      aspect: source.aspect,
      fileRef: source.fileRef,
      featured: false,
      baseLikes: 1,
      isRemix: true,
    );
    setState(() {
      _remixes.insert(0, created);
      _remixCache.insert(0, created);
      _liked.add(created.id);
      _likedCache.add(created.id);
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_remixesKey, jsonEncode([for (final r in _remixes.take(24)) r.toJson()]));
    await prefs.setStringList(_likedKey, _liked.toList()..sort());
  }

  Future<String?> _ref(_Item item) async {
    if (item.fileRef != null) return item.fileRef;
    final name = await ColliderApi.instance.download(item.url);
    return name == null ? null : 'downloaded/$name';
  }

  void _toast(String msg) {
    if (!mounted) return;
    final sideMargin = ((MediaQuery.sizeOf(context).width - 320) / 2).clamp(16.0, 999.0);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      duration: const Duration(seconds: 2),
      behavior: SnackBarBehavior.floating,
      margin: EdgeInsets.fromLTRB(sideMargin, 0, sideMargin, 96),
      backgroundColor: VColors.glassDark,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(VRadius.full)),
      content: Text(msg, textAlign: TextAlign.center, style: VType.callout()),
    ));
  }

  void _openInspector(List<_Item> items, int index) {
    final item = items[index];
    final similar = _allItems.where((o) => o.id != item.id && o.look == item.look).take(4).toList();
    showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Dismiss recipe inspector',
      barrierColor: Colors.black.withValues(alpha: 0.70),
      pageBuilder: (ctx, _, __) => _DiscoverRecipeDialog(
        item: item,
        similar: similar,
        isLiked: () => _liked.contains(item.id),
        isSaved: () => _saved.contains(item.id),
        onToggleLike: () => _toggleLikeId(item.id),
        onToggleSave: () async {
          await _toggleSaveId(item.id);
          _toast(_saved.contains(item.id) ? 'Saved to My Library' : 'Removed from My Library');
        },
        onRemixIntoFeed: (newPrompt) async {
          await _addRemixToFeed(item, newPrompt);
          if (ctx.mounted) Navigator.of(ctx).pop();
          _toast('Remix added to Discover feed');
        },
        onUseAsContext: () async {
          final ref = await _ref(item);
          if (ref != null) {
            final files = Drafts.files('composer');
            if (!files.contains(ref)) files.add(ref);
            Drafts.touch();
          }
          if (ctx.mounted) Navigator.of(ctx).pop();
          _toast('Added to composer context');
        },
        onUseAsSource: () async {
          final ref = await _ref(item);
          if (ctx.mounted) Navigator.of(ctx).pop();
          widget.onRemix(ref ?? item.url);
        },
        onOpenSimilar: (sim) {
          Navigator.of(ctx).pop();
          final idx = _allItems.indexWhere((x) => x.id == sim.id);
          if (idx >= 0) _openInspector(_allItems, idx);
        },
      ),
    );
  }

  void _send() {
    final t = _text.text.trim();
    if (t.isEmpty) return;
    _text.clear();
    Drafts.sent('discover');
    widget.onCreate(t);
  }

  Widget _buildFeaturedRow(List<_Item> featured) {
    if (featured.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(VSpace.sm, VSpace.xs, VSpace.sm, 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 2, bottom: 6),
            child: Text('Featured Pictures', style: VType.caption(color: VColors.textSecondary, weight: FontWeight.w600)),
          ),
          SizedBox(
            height: 118,
            child: EdgeFade(
              axis: Axis.horizontal,
              fadeHeight: 16,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                itemCount: featured.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, i) {
                  final it = featured[i];
                  return VPress(
                    onTap: () => _openInspector(featured, i),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(VRadius.md),
                      child: SizedBox(
                        width: 174,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            Image.network(
                              it.url,
                              fit: BoxFit.contain,
                              filterQuality: FilterQuality.high,
                              gaplessPlayback: true,
                              frameBuilder: (_, child, frame, sync) => frame == null && !sync ? const BreathingTile() : child,
                              errorBuilder: (_, __, ___) => const ColoredBox(color: Color(0x22FFFFFF)),
                            ),
                            DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  stops: const [0.45, 1.0],
                                  colors: [Colors.transparent, Colors.black.withValues(alpha: 0.72)],
                                ),
                              ),
                            ),
                            Positioned(
                              left: 8,
                              right: 8,
                              bottom: 7,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(it.model, maxLines: 1, style: VType.caption(color: VColors.accentCyan, weight: FontWeight.w600).copyWith(fontSize: 9.5)),
                                  Text(it.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: VType.body(color: Colors.white, weight: FontWeight.w600)),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLabeledLooksRow() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 8, 0, 6),
      child: SizedBox(
        height: 30,
        child: EdgeFade(
          axis: Axis.horizontal,
          fadeHeight: 18,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: VSpace.sm),
            itemCount: _labeledLooks.length,
            separatorBuilder: (_, __) => const SizedBox(width: 6),
            itemBuilder: (_, i) {
              final look = _labeledLooks[i];
              return VChip(
                label: look,
                selected: _selectedLook == look,
                onTap: () => setState(() => _selectedLook = look),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildFeed(List<_Item> items) {
    final featured = _curatedShowcase.where((i) => i.featured).toList();
    const cols = 2;
    const gap = 8.0;

    return CustomScrollView(
      physics: const BouncingScrollPhysics(),
      slivers: [
        if (widget.view == 'discover') SliverToBoxAdapter(child: _buildFeaturedRow(featured)),
        SliverToBoxAdapter(child: _buildLabeledLooksRow()),
        if (items.isEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 40),
              child: Text(
                'No images in this category yet.',
                textAlign: TextAlign.center,
                style: VType.body(color: VColors.textTertiary),
              ),
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(VSpace.sm, 4, VSpace.sm, VSpace.sm),
            sliver: SliverGrid(
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: cols,
                mainAxisSpacing: gap,
                crossAxisSpacing: gap,
                childAspectRatio: 3 / 4,
              ),
              delegate: SliverChildBuilderDelegate(
                (context, index) {
                  final it = items[index];
                  final isSaved = _saved.contains(it.id);
                  final isLiked = _liked.contains(it.id);
                  final likeCount = it.baseLikes + (isLiked ? 1 : 0);
                  return VPress(
                    onTap: () => _openInspector(items, index),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(VRadius.row),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Image.network(
                            it.url,
                            fit: BoxFit.contain,
                            filterQuality: FilterQuality.high,
                            gaplessPlayback: true,
                            frameBuilder: (_, child, frame, sync) => frame == null && !sync ? const BreathingTile() : child,
                            errorBuilder: (_, __, ___) => const ColoredBox(color: Color(0x22FFFFFF)),
                          ),
                          DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                stops: const [0.48, 1.0],
                                colors: [Colors.transparent, Colors.black.withValues(alpha: 0.76)],
                              ),
                            ),
                          ),
                          if (it.isRemix)
                            Positioned(
                              top: 6,
                              left: 6,
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                                decoration: BoxDecoration(
                                  color: VColors.accentCyan.withValues(alpha: 0.88),
                                  borderRadius: BorderRadius.circular(VRadius.full),
                                ),
                                child: Text('REMIX', style: VType.caption(color: Colors.black, weight: FontWeight.w700).copyWith(fontSize: 9)),
                              ),
                            ),
                          // Top-right quick actions: Like & Save to Library
                          Positioned(
                            top: 6,
                            right: 6,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                GestureDetector(
                                  onTap: () => _toggleLikeId(it.id),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: Colors.black.withValues(alpha: 0.45),
                                      borderRadius: BorderRadius.circular(VRadius.full),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          isLiked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                                          size: 13,
                                          color: isLiked ? const Color(0xFFFF4D6D) : Colors.white,
                                        ),
                                        const SizedBox(width: 3),
                                        Text('$likeCount', style: VType.caption(color: Colors.white, weight: FontWeight.w600).copyWith(fontSize: 9.5)),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                GestureDetector(
                                  onTap: () => _toggleSaveId(it.id),
                                  child: Container(
                                    width: 26,
                                    height: 26,
                                    decoration: BoxDecoration(
                                      color: Colors.black.withValues(alpha: 0.45),
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(
                                      isSaved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
                                      size: 14,
                                      color: isSaved ? VColors.accentCyan : Colors.white,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Positioned(
                            left: 8,
                            right: 8,
                            bottom: 8,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text('${it.model} · ${it.look}', maxLines: 1, style: VType.caption(color: VColors.accentCyan, weight: FontWeight.w600).copyWith(fontSize: 9.5)),
                                Text(it.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: VType.body(color: Colors.white, weight: FontWeight.w600)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
                childCount: items.length,
              ),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    final title = widget.view == 'gallery' ? 'My Library' : 'Discover';

    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.escape): widget.onClose,
      },
      child: Focus(
        autofocus: true,
        child: VWorkSurface(
          title: title,
          onClose: widget.onClose,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: _buildFeed(items)),
              Padding(
                padding: const EdgeInsets.fromLTRB(VSpace.sm, 4, VSpace.sm, VSpace.sm),
                child: VRecessed(
                  radius: VRadius.full,
                  padding: const EdgeInsets.fromLTRB(14, 4, 5, 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _text,
                          cursorColor: VColors.textPrimary,
                          textInputAction: TextInputAction.send,
                          style: VType.body(weight: FontWeight.w500),
                          decoration: InputDecoration(
                            hintText: 'Imagine a new picture…',
                            hintStyle: VType.body(color: const Color(0x99FFFFFF), weight: FontWeight.w400),
                            border: InputBorder.none,
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(vertical: 8),
                          ),
                          onSubmitted: (_) => _send(),
                        ),
                      ),
                      const SizedBox(width: 6),
                      VCircleButton(icon: Icons.arrow_upward_rounded, size: 32, selected: true, onTap: _send),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DiscoverRecipeDialog extends StatefulWidget {
  final _Item item;
  final List<_Item> similar;
  final bool Function() isLiked;
  final bool Function() isSaved;
  final Future<void> Function() onToggleLike;
  final Future<void> Function() onToggleSave;
  final Future<void> Function(String prompt) onRemixIntoFeed;
  final Future<void> Function() onUseAsContext;
  final Future<void> Function() onUseAsSource;
  final ValueChanged<_Item> onOpenSimilar;

  const _DiscoverRecipeDialog({
    required this.item,
    required this.similar,
    required this.isLiked,
    required this.isSaved,
    required this.onToggleLike,
    required this.onToggleSave,
    required this.onRemixIntoFeed,
    required this.onUseAsContext,
    required this.onUseAsSource,
    required this.onOpenSimilar,
  });

  @override
  State<_DiscoverRecipeDialog> createState() => _DiscoverRecipeDialogState();
}

class _DiscoverRecipeDialogState extends State<_DiscoverRecipeDialog> {
  late final TextEditingController _remixCtrl = TextEditingController(text: widget.item.prompt);

  @override
  void dispose() {
    _remixCtrl.dispose();
    super.dispose();
  }

  Widget _actionPill(IconData icon, String label, VoidCallback onTap, {bool active = false}) {
    return VPress(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
        decoration: BoxDecoration(
          color: active ? VColors.accentCyan.withValues(alpha: 0.22) : const Color(0x22FFFFFF),
          borderRadius: BorderRadius.circular(VRadius.full),
          border: Border.all(
            color: active ? VColors.accentCyan : const Color(0x38FFFFFF),
            width: 0.7,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: active ? VColors.accentCyan : Colors.white),
            const SizedBox(width: 5),
            Text(label, style: VType.caption(color: Colors.white, weight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final wide = size.width >= 720;
    final liked = widget.isLiked();
    final saved = widget.isSaved();

    return SafeArea(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: wide ? 780 : 380, maxHeight: size.height * 0.84),
            child: VGlass(
              material: VMaterial.modal,
              radius: VRadius.xl,
              padding: const EdgeInsets.all(16),
              child: Material(
                type: MaterialType.transparency,
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(widget.item.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: VType.headline()),
                          ),
                          VCircleButton(icon: Icons.close_rounded, tooltip: 'Close', onTap: () => Navigator.of(context).pop()),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Flex(
                        direction: wide ? Axis.horizontal : Axis.vertical,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(VRadius.lg),
                            child: SizedBox(
                              width: wide ? 260 : double.infinity,
                              height: wide ? 340 : 230,
                              child: InteractiveViewer(
                                minScale: 1.0,
                                maxScale: 3.5,
                                child: Image.network(widget.item.url, fit: BoxFit.contain, filterQuality: FilterQuality.high),
                              ),
                            ),
                          ),
                          SizedBox(width: wide ? 16 : 0, height: wide ? 0 : 12),
                          if (wide)
                            Expanded(child: _recipeColumn(liked, saved))
                          else
                            _recipeColumn(liked, saved),
                        ],
                      ),
                      if (widget.similar.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        Text('Similar Images · ${widget.item.look}', style: VType.caption(color: VColors.textSecondary, weight: FontWeight.w600)),
                        const SizedBox(height: 8),
                        SizedBox(
                          height: 92,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: widget.similar.length,
                            separatorBuilder: (_, __) => const SizedBox(width: 8),
                            itemBuilder: (_, i) {
                              final s = widget.similar[i];
                              return VPress(
                                onTap: () => widget.onOpenSimilar(s),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(VRadius.md),
                                  child: SizedBox(
                                    width: 72,
                                    child: Image.network(s.url, fit: BoxFit.contain, filterQuality: FilterQuality.high),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _recipeColumn(bool liked, bool saved) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('Generation Recipe', style: VType.caption(color: VColors.accentCyan, weight: FontWeight.w700)),
        const SizedBox(height: 6),
        VRecessed(
          radius: VRadius.md,
          padding: const EdgeInsets.all(10),
          child: TextField(
            controller: _remixCtrl,
            minLines: 2,
            maxLines: 4,
            style: VType.body(color: Colors.white),
            decoration: const InputDecoration(border: InputBorder.none, isDense: true, contentPadding: EdgeInsets.zero),
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            Text('Model: ${widget.item.model}', style: VType.caption(color: VColors.textSecondary)),
            Text('Look: ${widget.item.look}', style: VType.caption(color: VColors.textSecondary)),
            Text('Seed: ${widget.item.seed}', style: VType.caption(color: VColors.textSecondary)),
          ],
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _actionPill(
              liked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
              liked ? 'Liked (${widget.item.baseLikes + 1})' : 'Like (${widget.item.baseLikes})',
              () async {
                await widget.onToggleLike();
                if (mounted) setState(() {});
              },
              active: liked,
            ),
            _actionPill(Icons.auto_fix_high_rounded, 'Remix to Feed', () => widget.onRemixIntoFeed(_remixCtrl.text), active: true),
            _actionPill(
              saved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
              saved ? 'Saved to Library' : 'Save to Library',
              () async {
                await widget.onToggleSave();
                if (mounted) setState(() {});
              },
              active: saved,
            ),
            _actionPill(Icons.layers_outlined, 'Use as Context', widget.onUseAsContext),
            _actionPill(Icons.image_outlined, 'Use as Source', widget.onUseAsSource),
            _actionPill(Icons.copy_rounded, 'Copy Recipe', () {
              Clipboard.setData(ClipboardData(text: _remixCtrl.text));
            }),
          ],
        ),
      ],
    );
  }
}
