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

  const LaunchConfiguratorSheet({super.key, required this.onClose, required this.onLaunched});

  @override
  State<LaunchConfiguratorSheet> createState() => _LaunchConfiguratorSheetState();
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
  List<Map<String, dynamic>> _catalog = [];
  Map<String, dynamic> _settings = {};

  /// The models the server holds, so nobody ever has to look a name up.
  List<Map<String, dynamic>> _modelCatalog = [];

  /// A written-in value, in place of a choice. While one is set it wins.
  final Map<String, String> _overrides = {};
  final Set<String> _editing = {};
  final Map<String, TextEditingController> _overrideCtl = {};
  String? _status;
  final Set<String> _open = {};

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
      _catalog = _asMapList(cfg['key_catalog']);
      _modelCatalog = _asMapList(cfg['model_catalog']);
      _settings = settings;
      _loading = false;
    });
  }

  static Map<String, dynamic> _asMap(Object? v) =>
      v is Map ? v.map((k, x) => MapEntry('$k', x)) : <String, dynamic>{};

  static List<Map<String, dynamic>> _asMapList(Object? v) =>
      v is List ? v.whereType<Map>().map(_asMap).toList() : <Map<String, dynamic>>[];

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
        _error = 'That host is taken, or the server refused it. Pick another port.';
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
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(VRadius.card))),
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 18),
          children: [
            Text('Add a key from the catalog', style: VType.title2()),
            const SizedBox(height: 2),
            Text('Every key in API KEYS.txt, ready to add as a provider row.', style: VType.caption(color: VColors.textTertiary)),
            const SizedBox(height: 12),
            for (final k in _catalog)
              Container(
                margin: const EdgeInsets.only(bottom: 6),
                decoration: BoxDecoration(color: VColors.fillRow, borderRadius: BorderRadius.circular(VRadius.sm)),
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
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                      Text('${k['label'] ?? k['provider_name'] ?? 'Key'}', maxLines: 2, style: VType.headline()),
                      const SizedBox(height: 2),
                      Text('${k['category'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: VType.caption(color: VColors.textTertiary)),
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
        padding: phone ? const EdgeInsets.fromLTRB(12, 12, 12, 96) : const EdgeInsets.all(16),
        child: VGlass(
          material: VMaterial.modal,
          radius: VRadius.card,
          child: SizedBox(
            width: phone ? 340.0 : 460.0,
            height: phone ? size.height * 0.78 : size.height * 0.9,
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
                Text('Everything the app is running on right now.', style: VType.caption(color: VColors.textTertiary)),
              ],
            ),
          ),
          VCircleButton(icon: Icons.close_rounded, size: 30, tooltip: 'Close', onTap: widget.onClose),
        ]),
      );

  Widget _body() {
    if (_loading) {
      return const Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2)));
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
            _groupCard(g.key, _groupNames[g.key] ?? _human(g.key), g.value as Map),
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
        child: Column(children: [
          if (_status != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(children: [
                const Icon(Icons.check_circle_outline_rounded, size: 14, color: VColors.accentGreen),
                const SizedBox(width: 6),
                Expanded(child: Text(_status!, style: VType.caption(color: VColors.textSecondary))),
              ]),
            ),
          Row(children: [
            Expanded(child: VPress(onTap: widget.onClose, minHitSize: 44, child: _ghost('Not now'))),
            const SizedBox(width: 10),
            Expanded(
              flex: 2,
              child: VPress(
                onTap: _busy ? null : () => _saveEntry(),
                minHitSize: 44,
                child: Container(
                  height: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: VColors.fillActive,
                    borderRadius: BorderRadius.circular(VRadius.row),
                    border: Border.all(color: VColors.borderSubtle, width: 0.6),
                  ),
                  child: Text(_busy ? 'Working…' : 'Save all to config file',
                      style: VType.headline(color: VColors.textPrimary)),
                ),
              ),
            ),
          ]),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(
              child: VPress(
                onTap: _busy ? null : () => _restoreDefaults(),
                minHitSize: 44,
                child: _ghost('Restore defaults'),
              ),
            ),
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
                    boxShadow: VShadow.emissive(VColors.accentBlue, intensity: 0.45),
                  ),
                  child: Text(_busy ? 'Launching…' : 'Launch', style: VType.headline(color: Colors.white)),
                ),
              ),
            ),
          ]),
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
        decoration: BoxDecoration(color: VColors.fillRecessed, borderRadius: BorderRadius.circular(VRadius.sm)),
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
        _cardHead('Providers & keys', 'Who answers the ticker, and with which key.',
            trailing: _pill('Add from catalog', Icons.add_rounded, _addFromCatalog)),
        const SizedBox(height: 8),
        if (_providers.isEmpty)
          Text('No providers yet.', style: VType.caption(color: VColors.textTertiary)),
        for (var i = 0; i < _providers.length; i++) _providerRow(i, _providers[i]),
        const SizedBox(height: 8),
        VPress(onTap: _addBlankProvider, minHitSize: 44, child: _ghost('Add a provider row')),
      ]);

  Widget _providerRow(int i, Map<String, dynamic> p) {
    final id = 'prov$i';
    final open = _open.contains(id);
    final key = '${p['api_key'] ?? ''}';
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      decoration: BoxDecoration(color: VColors.fillRow, borderRadius: BorderRadius.circular(VRadius.sm)),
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
                    Text('${p['provider_name'] ?? 'Provider'}'.trim().isEmpty ? 'Provider' : '${p['provider_name']}',
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: VType.headline()),
                    const SizedBox(height: 2),
                    Text('${_mask(key)}  ·  ${p['api_endpoint_url'] ?? ''}',
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: VType.caption(color: VColors.textTertiary)),
                  ],
                ),
              ),
              Icon(open ? Icons.expand_less_rounded : Icons.expand_more_rounded, size: 18, color: VColors.textSecondary),
            ]),
          ),
        ),
        if (open)
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _label('Provider name'),
              _input('$id.name', '${p['provider_name'] ?? ''}', (v) => p['provider_name'] = v),
              const SizedBox(height: 8),
              _label('Endpoint'),
              _input('$id.ep', '${p['api_endpoint_url'] ?? ''}', (v) => p['api_endpoint_url'] = v),
              const SizedBox(height: 8),
              _label('API key'),
              Row(children: [
                Expanded(child: _valueChip(_revealKeys ? key : _mask(key), () => _pickKey(id, p))),
                const SizedBox(width: 6),
                _iconButton(Icons.edit_outlined, 'Write in a key', () => _editOverride('$id.key', key)),
              ]),
              if (_editing.contains('$id.key')) _overrideField('$id.key', key, (v) => p['api_key'] = v),
              const SizedBox(height: 8),
              _label('Models on this key'),
              Row(children: [
                Expanded(child: _valueChip('${p['extra_model_ids'] ?? ''}', () => _pickModels(id, p))),
                const SizedBox(width: 6),
                _iconButton(Icons.edit_outlined, 'Write in model ids',
                    () => _editOverride('$id.models', '${p['extra_model_ids'] ?? ''}')),
              ]),
              if (_editing.contains('$id.models'))
                _overrideField('$id.models', '${p['extra_model_ids'] ?? ''}', (v) => p['extra_model_ids'] = v),
              const SizedBox(height: 10),
              Row(children: [
                _pill(_revealKeys ? 'Hide keys' : 'Show keys', Icons.visibility_rounded,
                    () => setState(() => _revealKeys = !_revealKeys)),
                const Spacer(),
                _pill('Remove', Icons.delete_outline_rounded, () => setState(() => _providers.removeAt(i)), danger: true),
              ]),
            ]),
          ),
      ]),
    );
  }

  /// Picks a key from the catalog the server already holds: nobody has to go
  /// and find one.
  void _pickKey(String id, Map<String, dynamic> p) {
    final items = <(String, String, VoidCallback)>[];
    for (final k in _catalog) {
      final provider = k['provider_name'].toString();
      final label = k['label'].toString();
      items.add((
        label.isEmpty ? provider : label,
        provider,
        () => setState(() {
          p['api_key'] = k['api_key'].toString();
          p['api_endpoint_url'] = k['api_endpoint_url'].toString();
          p['provider_name'] = provider;
          p['extra_model_ids'] = k['extra_model_ids'].toString();
          p['purpose_in_app'] = k['consequence'].toString();
        }),
      ));
    }
    items.add((
      'Write in a key…',
      'Type the key yourself, in place of a choice',
      () => _editOverride('$id.key', p['api_key'].toString()),
    ));
    _openPicker('API key', items);
  }

  /// Picks the models a key may answer for: the catalog the server holds, one
  /// tap each.
  void _pickModels(String id, Map<String, dynamic> p) {
    final chosen =
        p['extra_model_ids'].toString().split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toSet();
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xF01A1E28),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(VRadius.card))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => SafeArea(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 18),
            children: [
              Text('Models on this key', style: VType.title2()),
              const SizedBox(height: 2),
              Text('Pick the models this key may answer for.', style: VType.caption(color: VColors.textTertiary)),
              const SizedBox(height: 10),
              for (final c in _modelCatalog)
                VPress(
                  minHitSize: 44,
                  onTap: () => setSheet(() {
                    final mid = c['model_id'].toString();
                    if (chosen.contains(mid)) {
                      chosen.remove(mid);
                    } else {
                      chosen.add(mid);
                    }
                  }),
                  child: Row(children: [
                    Icon(
                      chosen.contains(c['model_id'].toString())
                          ? Icons.check_box_rounded
                          : Icons.check_box_outline_blank_rounded,
                      size: 18,
                      color: VColors.accentBlue,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        c['display_name'].toString().isEmpty
                            ? c['model_id'].toString()
                            : c['display_name'].toString(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: VType.callout(color: VColors.textPrimary),
                      ),
                    ),
                  ]),
                ),
              const SizedBox(height: 12),
              VPress(
                minHitSize: 44,
                onTap: () {
                  Navigator.of(ctx).pop();
                  setState(() => p['extra_model_ids'] = chosen.join(', '));
                },
                child: _ghost('Use these models'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ---- ticker models -------------------------------------------------------

  Widget _modelsCard() => _card([
        _cardHead('Ticker response models', 'One model per tab on the ticker tape.',
            trailing: _pill('Add model', Icons.add_rounded, _addModelFromCatalog)),
        const SizedBox(height: 8),
        for (var i = 0; i < _models.length; i++) _modelRow(i, _models[i]),
      ]);

  Widget _modelRow(int i, Map<String, dynamic> m) {
    final id = 'mod$i';
    final open = _open.contains(id);
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      decoration: BoxDecoration(color: VColors.fillRow, borderRadius: BorderRadius.circular(VRadius.sm)),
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
                    Text('${m['display_name'] ?? m['model_id'] ?? 'Model'}',
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: VType.headline()),
                    const SizedBox(height: 2),
                    Text('${m['model_id'] ?? ''}',
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: VType.caption(color: VColors.textTertiary)),
                  ],
                ),
              ),
              Icon(open ? Icons.expand_less_rounded : Icons.expand_more_rounded, size: 18, color: VColors.textSecondary),
            ]),
          ),
        ),
        if (open)
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _label('Model'),
              Row(children: [
                Expanded(child: _valueChip('${m['model_id'] ?? ''}', () => _pickTickerModel(id, m))),
                const SizedBox(width: 6),
                _iconButton(Icons.edit_outlined, 'Write in a model id',
                    () => _editOverride('$id.model_id', '${m['model_id'] ?? ''}')),
              ]),
              if (_editing.contains('$id.model_id'))
                _overrideField('$id.model_id', '${m['model_id'] ?? ''}', (v) => m['model_id'] = v),
              for (final f in m.entries)
                if (f.key != 'model_id') ...[
                  const SizedBox(height: 8),
                  _label(_human(f.key)),
                  Row(children: [
                    Expanded(
                      child: _valueChip('${f.value ?? ''}',
                          () => _pickValue('$id.${f.key}', '${f.key}', f.value, (v) => m[f.key] = v)),
                    ),
                    const SizedBox(width: 6),
                    _iconButton(Icons.save_outlined, 'Save to config file', () => _saveEntry()),
                  ]),
                  if (_editing.contains('$id.${f.key}'))
                    _overrideField('$id.${f.key}', '${f.value ?? ''}', (v) => m[f.key] = v),
                ],
            ]),
          ),
      ]),
    );
  }

  void _addModelFromCatalog() {
    final items = <(String, String, VoidCallback)>[];
    for (final c in _modelCatalog) {
      final mid = c['model_id'].toString();
      if (mid.isEmpty) continue;
      final name = c['display_name'].toString().isEmpty ? mid : c['display_name'].toString();
      items.add((name, mid, () => setState(() {
            _models.add({
              'model_id': mid,
              'display_name': c['display_name'],
              'ticker_badge': c['ticker_badge'],
              'badge_color_hex': c['badge_color_hex'],
              'consequence': c['consequence'],
            });
          })));
    }
    _openPicker('Add a model to the ticker', items);
  }

  void _pickTickerModel(String id, Map<String, dynamic> m) {
    final items = <(String, String, VoidCallback)>[];
    for (final c in _modelCatalog) {
      final mid = c['model_id'].toString();
      if (mid.isEmpty) continue;
      final name = c['display_name'].toString().isEmpty ? mid : c['display_name'].toString();
      final creator = c['model_creator'].toString();
      items.add((name, creator.isEmpty ? mid : creator + ' · ' + mid, () => setState(() {
            m['model_id'] = mid;
            m['display_name'] = c['display_name'];
            m['ticker_badge'] = c['ticker_badge'];
            m['badge_color_hex'] = c['badge_color_hex'];
            m['consequence'] = c['consequence'];
          })));
    }
    items.add((
      'Write in a model id…',
      'Type it yourself, in place of a choice',
      () => _editOverride('$id.model_id', m['model_id'].toString()),
    ));
    _openPicker('Model', items);
  }

  // ---- other setting groups ------------------------------------------------

  Widget _groupCard(String key, String title, Map group) {
    final id = 'grp_$key';
    final open = _open.contains(id);
    return _card([
      _cardHead(
        title,
        null,
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          _pill('Defaults', Icons.restart_alt_rounded, () => _restoreDefaults(group: key)),
          const SizedBox(width: 8),
          VPress(
            minHitSize: 44,
            onTap: () => setState(() => open ? _open.remove(id) : _open.add(id)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text(open ? 'Hide' : 'Show', style: VType.caption(color: VColors.accentBlue, weight: FontWeight.w600)),
              Icon(open ? Icons.expand_less_rounded : Icons.expand_more_rounded, size: 16, color: VColors.accentBlue),
            ]),
          ),
        ]),
      ),
      if (open)
        for (final f in group.entries)
          _groupField('$id.${f.key}', '${f.key}', f.value, (nv) => group[f.key] = nv),
    ]);
  }

  Widget _groupField(String path, String label, dynamic value, ValueChanged<dynamic> onChanged) {
    if (value is Map) {
      final id = 'sub_$path';
      final open = _open.contains(id);
      return Container(
        margin: const EdgeInsets.only(top: 8),
        decoration: BoxDecoration(color: VColors.fillRow, borderRadius: BorderRadius.circular(VRadius.sm)),
        child: Column(children: [
          VPress(
            minHitSize: 44,
            onTap: () => setState(() => open ? _open.remove(id) : _open.add(id)),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              child: Row(children: [
                Expanded(child: Text(_human(label), style: VType.headline())),
                Icon(open ? Icons.expand_less_rounded : Icons.expand_more_rounded, size: 16, color: VColors.textSecondary),
              ]),
            ),
          ),
          if (open)
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                for (final f in (value as Map).entries)
                  _groupField('$path.${f.key}', '${f.key}', f.value, (nv) => (value as Map)[f.key] = nv),
              ]),
            ),
        ]),
      );
    }
    return _settingRow(path, label, value, onChanged);
  }

  /// True when a setting names a model, so it can be chosen from the catalog the
  /// server holds rather than typed.
  static bool _isModelLabel(String label) {
    final l = label.toLowerCase();
    return l.contains('model') || l.contains('agent') || l.contains('judge');
  }

  /// One setting: the value as a discrete choice, a written-in value in its
  /// place, and a button that writes this entry to the config file.
  Widget _settingRow(String path, String label, dynamic value, ValueChanged<dynamic> onChanged) {
    final editing = _editing.contains(path);
    final override = _overrides[path];
    final shown = override ?? (value is bool ? (value ? 'On' : 'Off') : value.toString());
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Text(_human(label),
                maxLines: 2, overflow: TextOverflow.ellipsis,
                style: VType.caption(color: VColors.textPrimary, weight: FontWeight.w600)),
          ),
          const SizedBox(width: 8),
          if (value is bool)
            VToggle(value: value as bool, onChanged: (v) => onChanged(v))
          else if (value is num)
            _stepper(value, (v) => onChanged(v))
          else
            _valueChip(shown, () => _pickValue(path, label, value, onChanged)),
          _iconButton(Icons.edit_outlined, 'Write in a value', () => _editOverride(path, value)),
          _iconButton(Icons.save_outlined, 'Save to config file', () => _saveEntry()),
        ]),
        if (editing) _overrideField(path, value, onChanged),
      ]),
    );
  }

  /// A number steps up and down; the written-in value stands in for it.
  Widget _stepper(num value, ValueChanged<num> onChanged) {
    final whole = value is int;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      _iconButton(Icons.remove_rounded, 'Lower', () => onChanged(whole ? value - 1 : value - 0.1)),
      SizedBox(
        width: 50,
        child: Text(value.toString(),
            textAlign: TextAlign.center, style: VType.caption(color: VColors.textPrimary, weight: FontWeight.w600)),
      ),
      _iconButton(Icons.add_rounded, 'Higher', () => onChanged(whole ? value + 1 : value + 0.1)),
    ]);
  }

  Widget _valueChip(String value, VoidCallback onTap) => VPress(
        minHitSize: 44,
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(maxWidth: 140),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: VColors.fillActive,
            borderRadius: BorderRadius.circular(VRadius.full),
            border: Border.all(color: VColors.borderSubtle, width: 0.6),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Flexible(
              child: Text(value.isEmpty ? 'Not set' : value,
                  maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: VType.caption(color: VColors.textPrimary, weight: FontWeight.w600)),
            ),
            const SizedBox(width: 4),
            const Icon(Icons.expand_more_rounded, size: 14, color: VColors.textSecondary),
          ]),
        ),
      );

  Widget _iconButton(IconData icon, String tip, VoidCallback onTap) => VPress(
        minHitSize: 44,
        onTap: onTap,
        tooltip: tip,
        child: SizedBox(width: 30, height: 40, child: Icon(icon, size: 16, color: VColors.textSecondary)),
      );

  /// The choices for one setting. A model comes from the catalog the server
  /// holds; anything else can be written in by hand.
  void _pickValue(String path, String label, dynamic value, ValueChanged<dynamic> onChanged) {
    final items = <(String, String, VoidCallback)>[];
    if (_isModelLabel(label)) {
      for (final m in _modelCatalog) {
        final mid = m['model_id'].toString();
        if (mid.isEmpty) continue;
        final name = m['display_name'].toString().isEmpty ? mid : m['display_name'].toString();
        final creator = m['model_creator'].toString();
        items.add((name, creator.isEmpty ? mid : creator + ' · ' + mid, () => onChanged(mid)));
      }
    }
    items.add((
      'Write in a value…',
      'Type the entry yourself, in place of a choice',
      () => _editOverride(path, value),
    ));
    if (value is String && value.isNotEmpty) {
      items.add(('Remove this entry', 'Leave it out of the config file', () => onChanged('')));
    }
    _openPicker(_human(label), items);
  }

  void _openPicker(String title, List<(String, String, VoidCallback)> items) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xF01A1E28),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(VRadius.card))),
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 18),
          children: [
            Text(title, style: VType.title2()),
            const SizedBox(height: 2),
            Text('Pick a value, or write one in.', style: VType.caption(color: VColors.textTertiary)),
            const SizedBox(height: 10),
            for (final it in items)
              VPress(
                minHitSize: 44,
                onTap: () {
                  Navigator.of(ctx).pop();
                  it.$3();
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(it.$1,
                        maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: VType.callout(color: VColors.textPrimary, weight: FontWeight.w600)),
                    if (it.$2.isNotEmpty)
                      Text(it.$2,
                          maxLines: 1, overflow: TextOverflow.ellipsis,
                          style: VType.footnote(color: VColors.textTertiary)),
                  ]),
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _editOverride(String path, dynamic value) {
    setState(() {
      if (_editing.contains(path)) {
        _editing.remove(path);
      } else {
        _editing.add(path);
        if (!_overrideCtl.containsKey(path)) {
          _overrideCtl[path] = TextEditingController(text: _overrides[path] ?? value.toString());
        }
      }
    });
  }

  /// The written-in value. It stands in for the choice, and it is what the config
  /// file receives.
  Widget _overrideField(String path, dynamic value, ValueChanged<dynamic> onChanged) {
    final ctl = _overrideCtl.putIfAbsent(
        path, () => TextEditingController(text: _overrides[path] ?? value.toString()));
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(color: VColors.fillRecessed, borderRadius: BorderRadius.circular(VRadius.sm)),
          child: TextField(
            controller: ctl,
            style: VType.callout(color: VColors.textPrimary),
            cursorColor: VColors.accentBlue,
            maxLines: 1,
            decoration: const InputDecoration(
              isDense: true,
              contentPadding: EdgeInsets.symmetric(vertical: 10),
              border: InputBorder.none,
            ),
          ),
        ),
        const SizedBox(height: 6),
        Row(children: [
          _pill('Use this value', Icons.check_rounded, () {
            setState(() {
              _overrides[path] = ctl.text;
              _editing.remove(path);
            });
            onChanged(ctl.text);
          }),
          const SizedBox(width: 6),
          _pill('Discard', Icons.close_rounded, () {
            setState(() {
              _overrides.remove(path);
              _editing.remove(path);
            });
            ctl.clear();
          }),
        ]),
      ]),
    );
  }

  /// Writes the configuration to the file on the server: one entry or all of them.
  Future<void> _saveEntry() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _status = null;
    });
    final ok = await ColliderApi.instance.saveConfig(
      host: _hostCtl.text.trim(),
      providers: _providers,
      settings: _settings,
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      _status = ok ? 'Saved to the config file.' : 'The server refused the save.';
    });
  }

  /// Puts the shipped defaults back, for one group or for everything.
  Future<void> _restoreDefaults({String? group}) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _status = null;
    });
    final d = await ColliderApi.instance.restoreDefaults(group: group);
    if (!mounted) return;
    if (d == null) {
      setState(() {
        _busy = false;
        _status = 'The server refused.';
      });
      return;
    }
    final settings = _asMap(d['settings']);
    setState(() {
      _providers = _asMapList(d['providers']);
      _models = _asMapList(settings['ticker_response_models']);
      _settings = settings;
      _busy = false;
      _status = group == null ? 'Defaults restored.' : 'Defaults restored for that group.';
    });
  }

  // ---- small parts ---------------------------------------------------------

  Widget _card(List<Widget> children) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: VColors.fillCell, borderRadius: BorderRadius.circular(VRadius.row)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: children),
      );

  Widget _cardHead(String title, String? sub, {Widget? trailing}) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(title, style: VType.headline()),
              if (sub != null) ...[
                const SizedBox(height: 2),
                Text(sub, style: VType.caption(color: VColors.textTertiary)),
              ],
            ]),
          ),
          if (trailing != null) trailing,
        ],
      );

  Widget _label(String t) => Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Text(t, style: VType.metaCaption(color: VColors.textTertiary, weight: FontWeight.w600)),
      );

  Widget _input(String key, String value, ValueChanged<String> onChanged, {bool obscure = false, bool numeric = false}) =>
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(color: VColors.fillRecessed, borderRadius: BorderRadius.circular(VRadius.sm)),
        child: TextFormField(
          key: ValueKey(key),
          initialValue: value,
          obscureText: obscure,
          keyboardType: numeric ? TextInputType.number : TextInputType.text,
          style: VType.callout(color: VColors.textPrimary),
          cursorColor: VColors.accentBlue,
          maxLines: 1,
          decoration: const InputDecoration(
            isDense: true,
            contentPadding: EdgeInsets.symmetric(vertical: 10),
            border: InputBorder.none,
          ),
          onChanged: onChanged,
        ),
      );

  Widget _pill(String label, IconData icon, VoidCallback onTap, {bool danger = false}) => VPress(
        minHitSize: 44,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            color: danger ? VColors.accentRed.withValues(alpha: 0.14) : VColors.fillActive,
            borderRadius: BorderRadius.circular(VRadius.full),
            border: Border.all(
              color: danger ? VColors.accentRed.withValues(alpha: 0.5) : VColors.borderSubtle,
              width: 0.6,
            ),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 13, color: danger ? VColors.accentRed : VColors.textSecondary),
            const SizedBox(width: 5),
            Text(label, style: VType.caption(color: danger ? VColors.accentRed : VColors.textPrimary, weight: FontWeight.w600)),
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
          border: Border.all(color: VColors.accentRed.withValues(alpha: 0.45), width: 0.6),
        ),
        child: Row(children: [
          const Icon(Icons.error_outline_rounded, size: 16, color: VColors.accentRed),
          const SizedBox(width: 8),
          Expanded(child: Text(message, style: VType.callout(color: VColors.textPrimary))),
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
