import 'dart:convert';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:webview_flutter/webview_flutter.dart';
import 'package:flutter/services.dart' show rootBundle;
import '../../core/ui/failure_bus.dart';
import '../../core/vision/vision_kit.dart';
import 'consensus_scene_frame.dart';
import 'consensus_view.dart';
import '../../core/api/collider_api.dart' as api;
import '../../models/model_def.dart';

/// Consensus Topology screen.
///
/// Drop-in of the consensus scene from collidermergedx3-glm
/// (src/components/ConsensusScene.tsx + consensus-scene-template.ts +
/// src/services/consensusView.ts, payload built as in ConsensusDrawer.tsx).
/// The scene is a self-contained HTML/CSS 2.5D map; it has no mesh or model
/// assets. On web it is hosted in an iframe fed by postMessage, as in the
/// source; on native it runs in a WebView fed by runJavaScript.
///
/// The scene sits in a window on every screen size and keeps its own header
/// (back / CONSENSUS / LABELS). Under each sphere is the model's name, written out.
class ConsensusWebView extends StatefulWidget {
  final VoidCallback? onClose;
  final Function(String modelId)? onModelSelected;
  final api.JobState? job;

  const ConsensusWebView({
    super.key,
    this.onClose,
    this.onModelSelected,
    this.job,
  });

  static String? _cachedHtml;
  static Future<String?> preload() async {
    if (_cachedHtml != null) return _cachedHtml;
    try {
      _cachedHtml = await rootBundle.loadString('assets/html/consensus.html');
    } catch (e) {
      // Without the page there is no scene to show, so the reason is reported
      // and the load is offered again.
      FailureBus.instance.report(
        id: 'consensus.page',
        title: 'The consensus scene could not be loaded',
        detail: shortFailureDetail(e),
        source: 'Consensus',
        onRetry: preload,
      );
    }
    return _cachedHtml;
  }

  @override
  State<ConsensusWebView> createState() => _ConsensusWebViewState();
}

class _DemoModel {
  final String id, label, short, color, view, reply;
  const _DemoModel(this.id, this.label, this.short, this.color, this.view, this.reply);
}

// No made-up run (Claude, 2026-10-17, after Grok's build): with nothing asked yet the map is empty.

class _ConsensusWebViewState extends State<ConsensusWebView> {
  static String _hex(Color c) => '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';
  static final Map<String, String> _payloadMemo = {};

  static String _plainReadable(String raw) {
    var s = raw
        .replaceAll(RegExp(r'\r\n?'), '\n')
        .replaceAll(RegExp(r'```[\s\S]*?```'), ' ')
        .replaceAll(RegExp(r'\*\*|__|`'), '')
        .replaceAll(RegExp(r'^\s*(?:#{1,6}|[-*>])\s+', multiLine: true), '')
        .replaceAll(RegExp(r'\n{2,}'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    return s;
  }

  static String _firstSentence(String s) {
    if (s.isEmpty) return '';
    final m = RegExp(r'^(.{12,160}?[.!?])(?:\s|$)').firstMatch(s);
    if (m != null) return m.group(1)!.trim();
    return s.length > 140 ? '${s.substring(0, 137).trimRight()}…' : s;
  }

  /// Models of the live session; none before anything has been asked.
  List<_DemoModel> get _models {
    final j = widget.job;
    if (j == null) return const [];
    return [
      for (final e in j.results.entries)
        if (e.value.status == 'done' && ModelRoster.byId(e.key) != null)
          () {
            final def = ModelRoster.byId(e.key)!;
            final readableReply = _plainReadable(e.value.text);
            final judgeEssence = _plainReadable(j.consensus.essences[e.key] ?? '');
            final modelEssence = _plainReadable(e.value.essence);
            final modelLine = _plainReadable(e.value.line);
            final shortView = [
              judgeEssence,
              modelEssence,
              modelLine,
              _firstSentence(readableReply),
            ].firstWhere((s) => s.isNotEmpty, orElse: () => '');
            return _DemoModel(
              e.key,
              def.label,
              def.label,
              _hex(def.providerColor),
              shortView,
              readableReply.isNotEmpty ? readableReply : shortView,
            );
          }(),
    ];
  }

  ConsensusResult get _result {
    final j = widget.job;
    if (j == null) return const ConsensusResult(claims: [], groups: []);
    final done = j.results.entries.where((e) => e.value.status == 'done').toList();
    return ConsensusResult(
      claims: [
        for (final e in done) ConsensusClaim(modelId: e.key, essence: e.value.essence, chains: j.consensus.chains[e.key] ?? 3),
      ],
      groups: j.consensus.groups.isNotEmpty ? j.consensus.groups : [for (final e in done) [e.key]],
      need: j.consensus.need,
      tieBreakBecause: j.consensus.tieBasis.isEmpty ? null : j.consensus.tieBasis,
    );
  }

  WebViewController? _controller;
  bool _isLoading = true;
  String? _html;
  // Live essences are full sentences; labels open on demand so the spheres stay readable.
  bool _labels = false;
  String _tab = 'total';
  String _lastPayload = '{}';

  @override
  void initState() {
    super.initState();
    if (ConsensusWebView._cachedHtml != null) {
      _html = ConsensusWebView._cachedHtml;
      if (kIsWeb) _isLoading = false;
      if (!kIsWeb) _initNative(_html!);
    } else {
      ConsensusWebView.preload().then((html) {
        if (!mounted || html == null) {
          if (mounted) setState(() => _isLoading = false);
          return;
        }
        setState(() {
          _html = html;
          if (kIsWeb) _isLoading = false;
        });
        if (!kIsWeb) _initNative(html);
      });
    }
  }

  void _initNative(String html) {
    try {
      final ctrl = WebViewController();
      try {
        ctrl.setJavaScriptMode(JavaScriptMode.unrestricted);
        ctrl.setBackgroundColor(const Color(0xFF07080B));
      } catch (e) {
        FailureBus.instance.report(
          id: 'consensus.configure',
          title: 'The consensus scene could not be set up',
          detail: shortFailureDetail(e),
          source: 'Consensus',
          severity: FailureSeverity.warning,
          onRetry: () => _initNative(html),
        );
      }
      try {
        ctrl.addJavaScriptChannel(
          'FlutterBridge',
          onMessageReceived: (JavaScriptMessage message) {
            if (message.message.contains('CLOSE')) {
              widget.onClose?.call();
            } else if (message.message.startsWith('MODEL:')) {
              final modelId = message.message.split(':')[1];
              widget.onModelSelected?.call(modelId);
            }
          },
        );
      } catch (e) {
        // Without the bridge the scene's buttons cannot talk back.
        FailureBus.instance.report(
          id: 'consensus.bridge',
          title: 'The consensus scene lost its link to the app',
          detail: shortFailureDetail(e),
          source: 'Consensus',
          onRetry: () => _initNative(html),
        );
      }
      try {
        ctrl.setNavigationDelegate(
          NavigationDelegate(
            onPageFinished: (String url) {
              if (mounted) {
                setState(() => _isLoading = false);
                _pushNative();
              }
            },
          ),
        );
      } catch (e) {
        FailureBus.instance.report(
          id: 'consensus.navigation',
          title: 'The consensus scene could not follow navigation',
          detail: shortFailureDetail(e),
          source: 'Consensus',
          severity: FailureSeverity.warning,
        );
      }
      setState(() => _controller = ctrl);
      ctrl.loadHtmlString(html);
    } catch (e) {
      FailureBus.instance.report(
        id: 'consensus.open',
        title: 'The consensus view could not be opened',
        detail: shortFailureDetail(e),
        source: 'Consensus',
        onRetry: () => _initNative(html),
      );
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _pushNative() {
    try {
      _controller?.runJavaScript('''
        (function(){
          if (window.ColliderConsensus) window.ColliderConsensus.update($_lastPayload);
          var b = document.getElementById('btnBack');
          if (b && !b.__flutterBound && window.FlutterBridge) {
            b.__flutterBound = true;
            b.addEventListener('click', function(){ FlutterBridge.postMessage('CLOSE'); });
          }
        })();
      ''');
    } catch (e) {
      // The scene stays on screen with its last state instead of going blank.
      FailureBus.instance.report(
        id: 'consensus.update',
        title: 'The consensus scene could not be updated',
        detail: shortFailureDetail(e),
        source: 'Consensus',
        severity: FailureSeverity.warning,
      );
    }
  }

  /// Scene payload, built as ConsensusDrawer.tsx builds `scenePayload`.
  String _buildPayload(double fieldW, double fieldH) {
    final j = widget.job;
    final doneSig = _models.map((m) => '${m.id}:${m.view.hashCode}:${m.reply.hashCode}').join(',');
    final memoKey = '${j?.id ?? "none"}|${j?.consensus.summary.hashCode}|$doneSig|${fieldW.round()}x${fieldH.round()}|$_labels|$_tab';
    final cached = _payloadMemo[memoKey];
    if (cached != null) return cached;

    // Solve sphere/label coordinates against the actual unobstructed .consensus-map stage
    // inside the window (desktop: left column beside 268px dissent panel; mobile: top stage).
    final stageW = fieldW >= 560 ? (fieldW - 268.0).clamp(240.0, fieldW) : fieldW;
    final stageH = (fieldH - 210.0).clamp(200.0, fieldH);
    final derived = deriveConsensus(_result)!;
    final mapScale = math.max(0.85, math.min(2.2, stageH / 230));
    int scaled(num px) => (px * mapScale).round();
    var nucleusSize = scaled(derived.nucleusSize);
    final nucleusRadius = nucleusSize / 2;
    final centerX = stageW / 2;
    final centerY = stageH * 0.44;
    final topPad = math.max(38.0, nucleusRadius + 18.0);
    final bottomReserve = _labels ? 104.0 : 48.0;
    final innerR = math.max(nucleusRadius + 30, 52.0);
    final outerR = math.max(
      innerR + 28,
      math.min(stageW / 2 - 74, math.min(centerY - topPad, stageH - bottomReserve - centerY)),
    );
    final placements = layoutByMatches(
      derived,
      _result,
      Field(width: stageW, height: stageH, centerX: centerX, centerY: centerY, innerR: innerR, outerR: outerR),
    );
    const edgePad = 72.0; // accommodate sphere + centered label inside stage bounds
    final maxHalf = stageW / 2 - edgePad;
    var extent = innerR;
    for (final p in placements) {
      extent = math.max(extent, (p.x - centerX).abs());
    }
    final fit = extent > maxHalf && maxHalf > 0 ? maxHalf / extent : 1.0;
    if (fit < 1.0) nucleusSize = (nucleusSize * fit).round();
    final byId = {
      for (final p in placements)
        p.modelId: Placed(
          modelId: p.modelId,
          x: centerX + (p.x - centerX) * fit,
          y: centerY + (p.y - centerY) * fit,
          unanchored: p.unanchored,
          linksToConsensus: p.linksToConsensus,
          inConsensus: p.inConsensus,
        ),
    };
    final claimById = {for (final c in derived.claims) c.modelId: c};

    final ms = <_DemoModel>[];
    final chains = <int>[];
    final agree = <bool>[];
    final meta = <Placed>[];
    final start = <Offset>[];
    for (final m in _models) {
      final p = byId[m.id];
      final c = claimById[m.id];
      if (p == null || c == null) continue;
      ms.add(m);
      chains.add(c.chains);
      agree.add(c.inConsensus);
      meta.add(p);
      start.add(Offset(p.x, p.y.clamp(topPad, stageH - bottomReserve).toDouble()));
    }
    final nuc = Offset(stageW / 2, centerY);
    const label = 14.0;
    const gap = 8.0;
    final top = topPad, bottom = math.max(topPad + 60, stageH - bottomReserve);
    var sizeScale = 1.0;
    var pos = List<Offset>.of(start);
    for (var attempt = 0; attempt < 14; attempt++) {
      pos = List<Offset>.of(start);
      final r = [for (final k in chains) (30 + k * 10) * sizeScale / 2 + label / 2];
      final nr = nucleusSize * sizeScale / 2 + label / 2;
      var clear = false;
      for (var it = 0; it < 300 && !clear; it++) {
        clear = true;
        for (var i = 0; i < pos.length; i++) {
          var d = pos[i] - nuc;
          var need = r[i] + nr + gap;
          if (d.distance < need) {
            clear = false;
            final dir = d.distance < 0.01 ? Offset(math.cos(i * 1.7), math.sin(i * 1.7)) : d / d.distance;
            pos[i] = nuc + dir * need;
          }
          for (var j = i + 1; j < pos.length; j++) {
            d = pos[j] - pos[i];
            need = r[i] + r[j] + gap;
            if (d.distance < need) {
              clear = false;
              final dir = d.distance < 0.01 ? Offset(math.cos(j * 2.3), math.sin(j * 2.3)) : d / d.distance;
              final push = (need - d.distance) / 2 + 0.5;
              pos[i] -= dir * push;
              pos[j] += dir * push;
            }
          }
        }
        for (var i = 0; i < pos.length; i++) {
          final ri = r[i];
          pos[i] = Offset(
            pos[i].dx.clamp(math.max(ri + 10, 56.0), math.max(ri + 10, stageW - math.max(ri + 10, 56.0))).toDouble(),
            pos[i].dy.clamp(top + ri, math.max(top + ri, bottom - ri)).toDouble(),
          );
        }
      }
      if (clear) break;
      sizeScale *= 0.9;
    }

    final models = <Map<String, dynamic>>[];
    for (var i = 0; i < ms.length; i++) {
      final m = ms[i];
      final yPct = ((pos[i].dy / stageH) * 100).clamp(16.0, 82.0);
      models.add({
        'id': m.id,
        'label': m.label,
        'short': m.short,
        'color': m.color,
        'tier': 'free',
        'view': m.view,
        'reply': m.reply,
        'agree': agree[i],
        'chainDepth': chains[i],
        'unanchored': meta[i].unanchored,
        'x': ((pos[i].dx / stageW) * 100).clamp(16.0, 84.0),
        'y': yPct,
      });
    }

    final encoded = jsonEncode({
      'models': models,
      'ratioN': derived.ratioN,
      'ratioM': derived.ratioM,
      'hasRun': true,
      'summary': derived.summary,
      'nucleusSize': (nucleusSize * sizeScale).round(),
      'sizeScale': sizeScale,
      'glowOpacity': derived.glowOpacity,
      'glowRadius': derived.glowRadius,
      'tieBecause': derived.tieBecause ?? '',
      'labels': _labels,
      'activeTab': _tab,
    });
    if (_payloadMemo.length > 32) _payloadMemo.remove(_payloadMemo.keys.first);
    _payloadMemo[memoKey] = encoded;
    return encoded;
  }

  Widget _scene(BoxConstraints c) {
    final w = c.maxWidth.isFinite && c.maxWidth > 0 ? c.maxWidth : 390.0;
    final h = c.maxHeight.isFinite && c.maxHeight > 0 ? c.maxHeight : 700.0;
    if (_models.isEmpty || deriveConsensus(_result) == null) return const SizedBox.expand();
    final payload = _buildPayload(w, h);
    if (!kIsWeb && payload != _lastPayload) {
      _lastPayload = payload;
      WidgetsBinding.instance.addPostFrameCallback((_) => _pushNative());
    }
    _lastPayload = payload;
    return Stack(
      children: [
        if (kIsWeb && _html != null)
          Positioned.fill(
            child: ConsensusSceneFrame(
              html: _html!,
              payloadJson: payload,
              onClose: widget.onClose,
              onLabelsChange: (v) => setState(() => _labels = v),
              onTabChange: (t) => setState(() => _tab = t),
            ),
          )
        else if (!kIsWeb && _controller != null)
          Positioned.fill(child: WebViewWidget(controller: _controller!))
        else if (!_isLoading)
          Center(child: Text('3D Agreement Cluster Topology', style: VType.headline())),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final isMobile = size.width < 768;
    final width = isMobile ? (size.width - 32).clamp(280.0, 460.0) : (size.width * 0.68).clamp(580.0, 860.0);
    final height = isMobile ? math.min(size.height - 140, 580.0) : (size.height * 0.72).clamp(480.0, 680.0);
    return Stack(
      fit: StackFit.expand,
      children: [
        VScrim(blur: true, onTap: widget.onClose),
        SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 64),
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0.0, end: 1.0),
                duration: const Duration(milliseconds: 280),
                curve: Curves.easeOutCubic,
                builder: (context, v, child) => Opacity(
                  opacity: v,
                  child: Transform.scale(scale: 0.97 + 0.03 * v, child: child),
                ),
                child: SizedBox(
                  width: width,
                  height: height,
                  child: VGlass(
                    material: VMaterial.work,
                    radius: VRadius.card,
                    padding: EdgeInsets.zero,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(VRadius.card),
                      child: LayoutBuilder(builder: (context, c) => _scene(c)),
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
