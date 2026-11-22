import 'package:flutter/widgets.dart';

/// Fallback placeholder on non-web targets; native targets use VideoPlayerController via ThemeLivingBackdrop/LiveFrames.
class NativeVideoSurface extends StatelessWidget {
  final String url;
  final bool playing;
  final bool blurred;
  final BoxFit fit;

  const NativeVideoSurface({
    super.key,
    required this.url,
    required this.playing,
    required this.blurred,
    this.fit = BoxFit.cover,
  });

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
