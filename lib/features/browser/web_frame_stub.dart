// Browser page surface (native platforms via webview_flutter).
import 'package:flutter/widgets.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../core/ui/failure_bus.dart';

class WebFrame extends StatefulWidget {
  final String url;
  final int reload;
  final double zoom;
  final void Function(String url, String title)? onNavigated;
  final void Function(String name)? onDownloaded;
  const WebFrame({super.key, required this.url, this.reload = 0, this.zoom = 1, this.onNavigated, this.onDownloaded});

  @override
  State<WebFrame> createState() => _WebFrameState();
}

class _WebFrameState extends State<WebFrame> {
  WebViewController? _controller;
  String _showing = '';

  @override
  void initState() {
    super.initState();
    _showing = widget.url;
    _create();
  }

  /// Builds the web view. A failure here leaves the surface with nothing in
  /// it, so it is reported and offered again rather than swallowed.
  void _create() {
    try {
      final ctrl = WebViewController()
        ..setJavaScriptMode(JavaScriptMode.unrestricted)
        ..setNavigationDelegate(
          NavigationDelegate(
            onPageFinished: (url) async {
              _showing = url;
              String title = '';
              try {
                title = (await _controller?.getTitle()) ?? '';
              } catch (e) {
                // The page loaded; only its title is missing.
                FailureBus.instance.report(
                  id: 'browser.title',
                  title: 'The page title could not be read',
                  detail: shortFailureDetail(e),
                  source: 'In-App Browser',
                  severity: FailureSeverity.warning,
                );
              }
              widget.onNavigated?.call(url, title);
            },
          ),
        )
        ..loadRequest(Uri.parse(widget.url));
      _controller = ctrl;
    } catch (e) {
      FailureBus.instance.report(
        id: 'browser.open',
        title: 'The page could not be opened',
        detail: shortFailureDetail(e),
        source: 'In-App Browser',
        onRetry: _create,
      );
    }
  }

  @override
  void didUpdateWidget(covariant WebFrame old) {
    super.didUpdateWidget(old);
    if (widget.reload != old.reload) {
      _controller?.reload();
    } else if (widget.url != _showing) {
      _showing = widget.url;
      _controller?.loadRequest(Uri.parse(widget.url));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_controller == null) return Center(child: Text(widget.url));
    return WebViewWidget(controller: _controller!);
  }
}
