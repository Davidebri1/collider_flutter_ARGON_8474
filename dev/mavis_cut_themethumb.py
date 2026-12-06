import io, os

p = 'lib/features/theme/theme_living_media.dart'
src = io.open(p, encoding='utf-8').read()
lines = src.split('\n')

block = '''/// A wallpaper that is a clip, as it stands when it is not playing.
///
/// The clip is the clip: the video itself, held paused on its own first frame. Nothing is copied
/// out of it, nothing is made beside it, and nothing has to be kept in step with it. On the web
/// that is the browser's own <video>; everywhere else it is the player's own texture.
class ThemeClip extends StatefulWidget {
  final WallpaperTheme theme;
  final BoxFit fit;
  final Widget? placeholder;

  const ThemeClip({super.key, required this.theme, this.fit = BoxFit.contain, this.placeholder});

  @override
  State<ThemeClip> createState() => _ThemeClipState();
}

class _ThemeClipState extends State<ThemeClip> {
  VideoPlayerController? _c;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _boot();
  }

  @override
  void didUpdateWidget(covariant ThemeClip old) {
    super.didUpdateWidget(old);
    if (old.theme.videoPath != widget.theme.videoPath) {
      _c?.dispose();
      _c = null;
      _ready = false;
      _boot();
    }
  }

  void _boot() {
    final path = widget.theme.videoPath;
    if (kIsWeb || path == null || path.isEmpty) return;
    final url = themeMediaUrl(path);
    final c = url.startsWith('http')
        ? VideoPlayerController.networkUrl(Uri.parse(url))
        : VideoPlayerController.asset(url);
    _c = c;
    c.initialize().then((_) async {
      await c.setVolume(0);
      if (!mounted || _c != c) {
        c.dispose();
        return;
      }
      setState(() => _ready = true);
    }).catchError((Object e) {
      debugPrint('ThemeClip: ' + e.toString());
      if (mounted && _c == c) {
        setState(() {
          _c = null;
          _ready = false;
        });
      }
      c.dispose();
    });
  }

  @override
  void dispose() {
    _c?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final empty = widget.placeholder ?? const ColoredBox(color: Color(0xFF0B0D13));
    final path = widget.theme.videoPath;
    if (path == null || path.isEmpty) return empty;
    if (kIsWeb) {
      return NativeVideoSurface(url: themeMediaUrl(path), playing: false, blurred: false, fit: widget.fit);
    }
    final c = _c;
    if (!_ready || c == null || !c.value.isInitialized || c.value.hasError) return empty;
    return FittedBox(
      fit: widget.fit,
      clipBehavior: Clip.hardEdge,
      child: SizedBox(width: c.value.size.width, height: c.value.size.height, child: VideoPlayer(c)),
    );
  }
}'''

assert lines[398].startswith('/// A wallpaper'), lines[398]
out = lines[:398] + block.split('\n') + lines[562:]
text = '\n'.join(out)

before = text
text = text.replace("import '../../core/media/video_first_frame.dart';\n", '')
text = text.replace("import '../../core/media/live_frames.dart';\n", "import '../../core/media/live_frames.dart';\nimport '../../core/media/native_video_surface.dart';\n")
text = text.replace("/// own; [ThemeThumb] draws the clip's own first frame in that case.", "/// own; [ThemeClip] holds the clip itself, paused, in that case.")
assert text != before

io.open(p, 'w', encoding='utf-8', newline='').write(text)

gone = []
for f in ['lib/core/media/video_first_frame.dart', 'lib/core/media/video_first_frame_web.dart', 'lib/core/media/video_first_frame_stub.dart']:
    if os.path.exists(f):
        os.unlink(f)
        gone.append(f)

print('lines now', len(text.split('\n')))
print('deleted', gone)
print('ThemeThumb left:', text.count('ThemeThumb'))
print('VideoFirstFrame left:', text.count('VideoFirstFrame'))