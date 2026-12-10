// E.D. — Collider — Signed: Gemini 4 Argon (2026-11-04)
import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../../core/api/collider_api.dart';
import '../../core/vision/vision_kit.dart';

/// The Launch Configurator (2026-11-04).
///
/// Opens over the app the moment the link is pressed, filled in with the settings the
/// running server is actually using (GET /api/config/data). The host port is the first
/// field; every other field the server knows about is there too, one collapsible group
/// at a time. Launch saves all of it and, when the port changed, brings Collider up on
/// the new host (POST /api/launch) — the app moves there.
class LaunchConfiguratorSheet extends StatefulWidget {
  final VoidCallback onClose;
  final void Function(String url) onLaunched;

  const LaunchConfiguratorSheet(
      {super.key, required this.onClose, required this.onLaunched});

  @override
  State<LaunchConfiguratorSheet> createState() =>
      _LaunchConfiguratorSheetState();
}

class _LaunchConfiguratorSheetState extends State<LaunchConfiguratorSheet> {
  static const _groupNames = <String, String>{
    'consensus_and_smartgen_agents': 'Consensus & Smart Gen',
    'prompt_modes_configuration': 'Prompt modes',
    'model_execution_and_stream_limits': 'Execution & stream limits',
    'in_app_browser_and_storage_limits': 'Browser & storage',
    'discover_market_image_generation': 'Discover Market',
    'live_wallpaper_themes_and_store': 'Wallpaper themes & store',
  };

  bool _loading = true;
  bool _busy = false;
  bool _revealKeys = false;
  String? _error;

  final TextEditingController _hostCtl = TextEditingController();

  List<Map<String, dynamic>> _providers = [];
  List<Map<String, dynamic>> _models = [];
  List<Map<String, dynamic>> _modelCatalog = [];
  List<Map<String, dynamic>> _catalog = [];
  Map<String, dynamic> _settings = {};
  final Set<String> _open = {
    'grp_consensus_and_smartgen_agents',
    'grp_prompt_modes_configuration',
  };

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _hostCtl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final d = await ColliderApi.instance.configData();
    if (!mounted) return;
    if (d == null) {
      setState(() {
        _loading = false;
        _error = 'The server did not answer the configurator.';
      });
      return;
    }
    final cfg = jsonDecode(jsonEncode(d)) as Map<String, dynamic>;
    final settings = _asMap(cfg['settings']);
    setState(() {
      _hostCtl.text = '${cfg['host'] ?? ''}';
      _providers = _asMapList(cfg['providers']);
      _models = _asMapList(settings['ticker_response_models']);
      _modelCatalog = _asMapList(cfg['model_catalog']);
      _catalog = _asMapList(cfg['key_catalog']);
      _settings = settings;
      _loading = false;
    });
  }

  static Map<String, dynamic> _asMap(Object? v) =>
      v is Map ? v.map((k, x) => MapEntry('$k', x)) : <String, dynamic>{};

  static List<Map<String, dynamic>> _asMapList(Object? v) => v is List
      ? v.whereType<Map>().map(_asMap).toList()
      : <Map<String, dynamic>>[];

  Future<void> _launch() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final r = await ColliderApi.instance.launch({
      'host': _hostCtl.text.trim(),
      'providers': _providers,
      'settings': _settings,
    });
    if (!mounted) return;
    if (r == null) {
      setState(() {
        _busy = false;
        _error =
            'That host is taken, or the server refused it. Pick another port.';
      });
      return;
    }
    setState(() => _busy = false);
    widget.onLaunched('${r['url'] ?? ''}');
  }

  void _pickPort() {
    final r = 20000 + (DateTime.now().millisecondsSinceEpoch % 40000);
    setState(() => _hostCtl.text = '$r');
  }

  void _addBlankProvider() {
    setState(() {
      _providers.add({
        'provider_name': 'New provider',
        'purpose_in_app': '',
        'api_endpoint_url': '',
        'api_key': '',
        'extra_model_ids': '',
      });
      _open.add('prov${_providers.length - 1}');
    });
  }

  void _addFromCatalog() {
    if (_catalog.isEmpty) return;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xF01A1E28),
      shape: const RoundedRectangleBorder(
          borderRadius:
              BorderRadius.vertical(top: Radius.circular(VRadius.card))),
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 18),
          children: [
            Text('Add a key from the catalog', style: VType.title2()),
            const SizedBox(height: 2),
            Text('Every key in API KEYS.txt, ready to add as a provider row.',
                style: VType.caption(color: VColors.textTertiary)),
            const SizedBox(height: 12),
            for (final k in _catalog)
              Container(
                margin: const EdgeInsets.only(bottom: 6),
                decoration: BoxDecoration(
                    color: VColors.fillRow,
                    borderRadius: BorderRadius.circular(VRadius.sm)),
                child: VPress(
                  minHitSize: 44,
                  onTap: () {
                    setState(() {
                      _providers.add({
                        'provider_name': '${k['provider_name'] ?? ''}',
                        'purpose_in_app': '${k['consequence'] ?? ''}',
                        'api_endpoint_url': '${k['api_endpoint_url'] ?? ''}',
                        'api_key': '${k['api_key'] ?? ''}',
                        'extra_model_ids': '${k['extra_model_ids'] ?? ''}',
                      });
                      _open.add('prov${_providers.length - 1}');
                    });
                    Navigator.of(ctx).pop();
                  },
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('${k['label'] ?? k['provider_name'] ?? 'Key'}',
                              maxLines: 2, style: VType.headline()),
                          const SizedBox(height: 2),
                          Text('${k['category'] ?? ''}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style:
                                  VType.caption(color: VColors.textTertiary)),
                        ]),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final phone = size.width < 700;
    return Align(
      alignment: phone ? Alignment.bottomCenter : Alignment.centerRight,
      child: Padding(
        padding: phone ? EdgeInsets.zero : const EdgeInsets.all(16),
        child: VGlass(
          material: VMaterial.modal,
          radius: VRadius.card,
          child: SizedBox(
            width: phone ? size.width : 460,
            height: phone ? size.height * 0.94 : size.height * 0.9,
            child: Column(
              children: [
                _header(),
                Expanded(child: _body()),
                _footer(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _header() => Padding(
        padding: const EdgeInsets.fromLTRB(18, 14, 10, 10),
        child: Row(children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Launch Configurator', style: VType.title()),
                const SizedBox(height: 2),
                Text('Everything the app is running on right now.',
                    style: VType.caption(color: VColors.textTertiary)),
              ],
            ),
          ),
          VCircleButton(
              icon: Icons.close_rounded,
              size: 30,
              tooltip: 'Close',
              onTap: widget.onClose),
        ]),
      );

  Widget _body() {
    if (_loading) {
      return const Center(child: Text('Loading…', style: TextStyle(color: Colors.white70, fontSize: 12)));
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
      children: [
        _hostCard(),
        const SizedBox(height: 10),
        _providersCard(),
        const SizedBox(height: 10),
        _modelsCard(),
        const SizedBox(height: 10),
        for (final g in _settings.entries)
          if (g.key != 'ticker_response_models' && g.value is Map) ...[
            _groupCard(
                g.key, _groupNames[g.key] ?? _human(g.key), g.value as Map),
            const SizedBox(height: 10),
          ],
        if (_error != null) _errorCard(_error!),
      ],
    );
  }

  Widget _footer() => Container(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
        decoration: const BoxDecoration(
          color: Color(0x22000000),
          border: Border(top: BorderSide(color: VColors.borderSubtle)),
        ),
        child: Row(children: [
          Expanded(
              child: VPress(
                  onTap: widget.onClose,
                  minHitSize: 44,
                  child: _ghost('Not now'))),
          const SizedBox(width: 10),
          Expanded(
            flex: 2,
            child: VPress(
              onTap: _busy ? null : _launch,
              minHitSize: 44,
              child: Container(
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: VColors.accentBlue,
                  borderRadius: BorderRadius.circular(VRadius.row),
                  boxShadow:
                      VShadow.emissive(VColors.accentBlue, intensity: 0.45),
                ),
                child: Text(_busy ? 'Launching…' : 'Launch',
                    style: VType.headline(color: Colors.white)),
              ),
            ),
          ),
        ]),
      );

  // ---- host ----------------------------------------------------------------

  Widget _hostCard() => _card([
        _cardHead('Session host port', 'Where this session serves the app.'),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: _hostInput()),
          const SizedBox(width: 8),
          _pill('Pick another', Icons.casino_rounded, _pickPort),
        ]),
        const SizedBox(height: 8),
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: _hostCtl,
          builder: (_, v, __) => Text(
            'Serves the app at http://127.0.0.1:${v.text.trim()}/',
            style: VType.footnote(color: VColors.textTertiary),
          ),
        ),
      ]);

  Widget _hostInput() => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
            color: VColors.fillRecessed,
            borderRadius: BorderRadius.circular(VRadius.sm)),
        child: TextField(
          controller: _hostCtl,
          keyboardType: TextInputType.number,
          style: VType.headline(color: VColors.textPrimary),
          cursorColor: VColors.accentBlue,
          decoration: const InputDecoration(
            isDense: true,
            contentPadding: EdgeInsets.symmetric(vertical: 10),
            border: InputBorder.none,
          ),
        ),
      );

  // ---- providers -----------------------------------------------------------

  Widget _providersCard() => _card([
        _cardHead(
            'Providers & keys', 'Who answers the ticker, and with which key.',
            trailing:
                _pill('Add from catalog', Icons.add_rounded, _addFromCatalog)),
        const SizedBox(height: 8),
        if (_providers.isEmpty)
          Text('No providers yet.',
              style: VType.caption(color: VColors.textTertiary)),
        for (var i = 0; i < _providers.length; i++)
          _providerRow(i, _providers[i]),
        const SizedBox(height: 8),
        VPress(
            onTap: _addBlankProvider,
            minHitSize: 44,
            child: _ghost('Add a provider row')),
      ]);

  Widget _providerRow(int i, Map<String, dynamic> p) {
    final id = 'prov$i';
    final open = _open.contains(id);
    final key = '${p['api_key'] ?? ''}';
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      decoration: BoxDecoration(
          color: VColors.fillRow,
          borderRadius: BorderRadius.circular(VRadius.sm)),
      child: Column(children: [
        VPress(
          minHitSize: 44,
          onTap: () => setState(() => open ? _open.remove(id) : _open.add(id)),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: Row(children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                        '${p['provider_name'] ?? 'Provider'}'.trim().isEmpty
                            ? 'Provider'
                            : '${p['provider_name']}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: VType.headline()),
                    const SizedBox(height: 2),
                    Text('${_mask(key)}  ·  ${p['api_endpoint_url'] ?? ''}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: VType.caption(color: VColors.textTertiary)),
                  ],
                ),
              ),
              Icon(open ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                  size: 18, color: VColors.textSecondary),
            ]),
          ),
        ),
        if (open)
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _label('Provider name'),
              _input('$id.name', '${p['provider_name'] ?? ''}',
                  (v) => p['provider_name'] = v),
              const SizedBox(height: 8),
              _label('Endpoint'),
              _input('$id.ep', '${p['api_endpoint_url'] ?? ''}',
                  (v) => p['api_endpoint_url'] = v),
              const SizedBox(height: 8),
              _label('API key'),
              _input('$id.key', key, (v) => p['api_key'] = v,
                  obscure: !_revealKeys),
              const SizedBox(height: 8),
              _label('Extra model ids'),
              _input('$id.models', '${p['extra_model_ids'] ?? ''}',
                  (v) => p['extra_model_ids'] = v),
              const SizedBox(height: 10),
              Row(children: [
                _pill(
                    _revealKeys ? 'Hide keys' : 'Show keys',
                    Icons.visibility_rounded,
                    () => setState(() => _revealKeys = !_revealKeys)),
                const Spacer(),
                _pill('Remove', Icons.delete_outline_rounded,
                    () => setState(() => _providers.removeAt(i)),
                    danger: true),
              ]),
            ]),
          ),
      ]),
    );
  }

  // ---- ticker models -------------------------------------------------------

  Widget _modelsCard() => _card([
        _cardHead(
            'Ticker response models', 'One model per tab on the ticker tape.',
            trailing:
                _pill('Add a model', Icons.add_rounded, _addFromModelCatalog)),
        const SizedBox(height: 8),
        if (_models.isEmpty)
          Text('No models yet. Add one from the running list.',
              style: VType.caption(color: VColors.textTertiary)),
        for (var i = 0; i < _models.length; i++) _modelRow(i, _models[i]),
      ]);

  /// The model picker: every model the running server knows, one tap to choose. Typing a
  /// model id is not needed anywhere (2026-11-09).
  Future<Map<String, dynamic>?> _pickModel({bool onlyMissing = false}) {
    const already = 'Already on the tape';
    final present = {for (final m in _models) '${m['model_id'] ?? ''}'};
    final rows = [
      for (final m in _modelCatalog)
        if (!onlyMissing || !present.contains('${m['model_id'] ?? ''}'))
          (
            '${m['display_name'] ?? 'Model'}',
            '${m['model_id'] ?? ''}',
            '${m['model_creator'] ?? ''}${present.contains('${m['model_id'] ?? ''}') ? '  ·  $already' : ''}',
            m,
          ),
    ];
    return showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      backgroundColor: const Color(0xF01A1E28),
      shape: const RoundedRectangleBorder(
          borderRadius:
              BorderRadius.vertical(top: Radius.circular(VRadius.card))),
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 18),
          children: [
            Text('Choose a model', style: VType.title2()),
            const SizedBox(height: 2),
            Text('The running servers list, one tap each.',
                style: VType.caption(color: VColors.textTertiary)),
            const SizedBox(height: 12),
            if (rows.isEmpty)
              Text('Every model on the list is already on the tape.',
                  style: VType.caption(color: VColors.textTertiary)),
            for (final r in rows)
              Container(
                margin: const EdgeInsets.only(bottom: 6),
                decoration: BoxDecoration(
                    color: VColors.fillRow,
                    borderRadius: BorderRadius.circular(VRadius.sm)),
                child: VPress(
                  minHitSize: 44,
                  onTap: () => Navigator.of(ctx).pop(r.$4),
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(r.$1, maxLines: 2, style: VType.headline()),
                          const SizedBox(height: 2),
                          Text(r.$2,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style:
                                  VType.caption(color: VColors.textTertiary)),
                          if (r.$3.trim().isNotEmpty) ...[
                            const SizedBox(height: 1),
                            Text(r.$3,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: VType.metaCaption(
                                    color: VColors.textSecondary)),
                          ],
                        ]),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _addFromModelCatalog() async {
    if (_modelCatalog.isEmpty) return;
    final chosen = await _pickModel(onlyMissing: true);
    if (chosen != null && mounted) setState(() => _models.add({...chosen}));
  }

  /// The chosen catalog row fills the fields the tape reads; anything the row carried beyond
  /// the catalog's shape (a custom instruction, a temperature) stays.
  void _applyCatalog(Map<String, dynamic> m, Map<String, dynamic> pick) {
    for (final k in const [
      'model_id',
      'display_name',
      'ticker_badge',
      'model_creator',
      'api_provider_route',
      'badge_color_hex',
    ]) {
      if (pick.containsKey(k)) m[k] = pick[k];
    }
  }

  Widget _modelRow(int i, Map<String, dynamic> m) {
    final id = 'mod$i';
    final open = _open.contains(id);
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      decoration: BoxDecoration(
          color: VColors.fillRow,
          borderRadius: BorderRadius.circular(VRadius.sm)),
      child: Column(children: [
        VPress(
          minHitSize: 44,
          onTap: () => setState(() => open ? _open.remove(id) : _open.add(id)),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 8, 6, 8),
            child: Row(children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('${m['display_name'] ?? m['model_id'] ?? 'Model'}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: VType.headline()),
                    const SizedBox(height: 2),
                    Text('${m['model_id'] ?? ''}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: VType.caption(color: VColors.textTertiary)),
                  ],
                ),
              ),
              VCircleButton(
                icon: Icons.close_rounded,
                size: 26,
                tooltip: 'Remove',
                onTap: () => setState(() => _models.removeAt(i)),
              ),
              const SizedBox(width: 2),
              Icon(open ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                  size: 18, color: VColors.textSecondary),
              const SizedBox(width: 6),
            ]),
          ),
        ),
        if (open)
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (final f in m.entries)
                if (f.key != 'model_id') ...[
                  _label(_human(f.key)),
                  _input(
                      '$id.${f.key}', '${f.value ?? ''}', (v) => m[f.key] = v),
                  const SizedBox(height: 8),
                ],
              _label('model id'),
              _input('$id.model_id', '${m['model_id'] ?? ''}',
                  (v) => m['model_id'] = v),
              const SizedBox(height: 10),
              Row(children: [
                _pill('Choose from list', Icons.list_rounded, () async {
                  final pick = await _pickModel();
                  if (pick != null) setState(() => _applyCatalog(m, pick));
                }),
                const Spacer(),
                _pill('Remove', Icons.delete_outline_rounded,
                    () => setState(() => _models.removeAt(i)),
                    danger: true),
              ]),
            ]),
          ),
      ]),
    );
  }

  // ---- other setting groups ------------------------------------------------

  Widget _groupCard(String key, String title, Map group) {
    final id = 'grp_$key';
    final open = _open.contains(id);
    return _card([
      _cardHead(
        title,
        null,
        trailing: VPress(
          minHitSize: 44,
          onTap: () => setState(() => open ? _open.remove(id) : _open.add(id)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Text(open ? 'Hide' : 'Show',
                style: VType.caption(
                    color: VColors.accentBlue, weight: FontWeight.w600)),
            Icon(open ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                size: 16, color: VColors.accentBlue),
          ]),
        ),
      ),
      if (open)
        for (final f in group.entries)
          _groupField(
              '$id.${f.key}', '${f.key}', f.value, (nv) => group[f.key] = nv),
    ]);
  }

  Widget _groupField(String path, String label, dynamic value,
      ValueChanged<dynamic> onChanged) {
    if (value is Map) {
      final id = 'sub_$path';
      final open = _open.contains(id);
      return Container(
        margin: const EdgeInsets.only(top: 8),
        decoration: BoxDecoration(
            color: VColors.fillRow,
            borderRadius: BorderRadius.circular(VRadius.sm)),
        child: Column(children: [
          VPress(
            minHitSize: 44,
            onTap: () =>
                setState(() => open ? _open.remove(id) : _open.add(id)),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              child: Row(children: [
                Expanded(child: Text(_human(label), style: VType.headline())),
                Icon(
                    open
                        ? Icons.expand_less_rounded
                        : Icons.expand_more_rounded,
                    size: 16,
                    color: VColors.textSecondary),
              ]),
            ),
          ),
          if (open)
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final f in value.entries)
                      _groupField('$path.${f.key}', '${f.key}', f.value,
                          (nv) => value[f.key] = nv),
                  ]),
            ),
        ]),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _label(_human(label)),
        _generic(path, value, onChanged),
      ]),
    );
  }

  Widget _generic(String path, dynamic value, ValueChanged<dynamic> onChanged) {
    if (value is bool) {
      return VPress(
        minHitSize: 44,
        onTap: () => onChanged(!value),
        child: Row(children: [
          Expanded(
            child: Text(value ? 'On' : 'Off',
                style: VType.callout(
                    color: value ? VColors.accentGreen : VColors.textSecondary,
                    weight: FontWeight.w600)),
          ),
          Container(
            width: 42,
            height: 24,
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: value
                  ? VColors.accentGreen.withValues(alpha: 0.85)
                  : VColors.fillRecessed,
              borderRadius: BorderRadius.circular(VRadius.full),
            ),
            child: AnimatedAlign(
              alignment: value ? Alignment.centerRight : Alignment.centerLeft,
              duration: VMotion.fast,
              child: Container(
                  width: 18,
                  height: 18,
                  decoration: const BoxDecoration(
                      color: Colors.white, shape: BoxShape.circle)),
            ),
          ),
        ]),
      );
    }
    if (value is num) {
      return _input(
          path, '$value', (v) => onChanged(num.tryParse(v.trim()) ?? value),
          numeric: true);
    }
    if (value is List) {
      return _input(
        path,
        value.map((e) => '$e').join(', '),
        (v) => onChanged(v
            .split(',')
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .toList()),
      );
    }
    return _input(path, '$value', (v) => onChanged(v));
  }

  // ---- small parts ---------------------------------------------------------

  Widget _card(List<Widget> children) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
            color: VColors.fillCell,
            borderRadius: BorderRadius.circular(VRadius.row)),
        child: Column(
            crossAxisAlignment: CrossAxisAlignment.start, children: children),
      );

  Widget _cardHead(String title, String? sub, {Widget? trailing}) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(title, style: VType.headline()),
                  if (sub != null) ...[
                    const SizedBox(height: 2),
                    Text(sub,
                        style: VType.caption(color: VColors.textTertiary)),
                  ],
                ]),
          ),
          if (trailing != null) trailing,
        ],
      );

  Widget _label(String t) => Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Text(t,
            style: VType.metaCaption(
                color: VColors.textTertiary, weight: FontWeight.w600)),
      );

  Widget _input(String key, String value, ValueChanged<String> onChanged,
      {bool obscure = false, bool numeric = false}) {
    final lower = key.toLowerCase();
    final multiline = !obscure &&
        !numeric &&
        (lower.contains('instruction') ||
            lower.contains('prompt') ||
            lower.contains('summary') ||
            lower.contains('chain') ||
            lower.contains('extraction') ||
            value.contains('\n'));
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
          color: VColors.fillRecessed,
          borderRadius: BorderRadius.circular(VRadius.sm)),
      child: TextFormField(
        key: ValueKey(key),
        initialValue: value,
        obscureText: obscure,
        keyboardType: multiline
            ? TextInputType.multiline
            : (numeric ? TextInputType.number : TextInputType.text),
        textInputAction:
            multiline ? TextInputAction.newline : TextInputAction.done,
        style: VType.callout(color: VColors.textPrimary),
        cursorColor: VColors.accentBlue,
        minLines: multiline ? 4 : 1,
        maxLines: obscure ? 1 : (multiline ? 16 : 1),
        decoration: const InputDecoration(
          isDense: true,
          contentPadding: EdgeInsets.symmetric(vertical: 10),
          border: InputBorder.none,
        ),
        onChanged: onChanged,
      ),
    );
  }

  Widget _pill(String label, IconData icon, VoidCallback onTap,
          {bool danger = false}) =>
      VPress(
        minHitSize: 44,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            color: danger
                ? VColors.accentRed.withValues(alpha: 0.14)
                : VColors.fillActive,
            borderRadius: BorderRadius.circular(VRadius.full),
            border: Border.all(
              color: danger
                  ? VColors.accentRed.withValues(alpha: 0.5)
                  : VColors.borderSubtle,
              width: 0.6,
            ),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon,
                size: 13,
                color: danger ? VColors.accentRed : VColors.textSecondary),
            const SizedBox(width: 5),
            Text(label,
                style: VType.caption(
                    color: danger ? VColors.accentRed : VColors.textPrimary,
                    weight: FontWeight.w600)),
          ]),
        ),
      );

  Widget _ghost(String label) => Container(
        height: 44,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: VColors.fillRecessed,
          borderRadius: BorderRadius.circular(VRadius.row),
          border: Border.all(color: VColors.borderSubtle, width: 0.6),
        ),
        child: Text(label, style: VType.headline(color: VColors.textSecondary)),
      );

  Widget _errorCard(String message) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: VColors.accentRed.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(VRadius.row),
          border: Border.all(
              color: VColors.accentRed.withValues(alpha: 0.45), width: 0.6),
        ),
        child: Row(children: [
          const Icon(Icons.error_outline_rounded,
              size: 16, color: VColors.accentRed),
          const SizedBox(width: 8),
          Expanded(
              child: Text(message,
                  style: VType.callout(color: VColors.textPrimary))),
        ]),
      );

  /// A key never shows whole in the list: the first six characters and the last four.
  static String _mask(String key) {
    if (key.isEmpty) return 'no key';
    if (key.length <= 12) return key;
    return '${key.substring(0, 6)}…${key.substring(key.length - 4)}';
  }

  static String _human(String key) {
    final words = key.replaceAll('_', ' ').trim();
    if (words.isEmpty) return key;
    return words[0].toUpperCase() + words.substring(1);
  }
}
