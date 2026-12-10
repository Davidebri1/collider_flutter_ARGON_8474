import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import '../vision/vision_kit.dart';

/// A hand-off between two surfaces.
///
/// The thing the reader touched does not vanish and a new thing appear in its
/// place: the same element travels from where it was to where the next surface
/// opens, and dissolves into it. The motion is the continuity between the two
/// surfaces - without it, a surface change is a cut.
class SharedElementHandoff {
  SharedElementHandoff._();

  /// The flight itself: a critically damped spring that settles into place.
  ///
  /// Damping ratio 0.75 and stiffness 120 - the values the rest of the app's
  /// motion is tuned to - so the hand-off has weight without wobbling.
  static final spring = SpringDescription.withDampingRatio(
    mass: 1,
    stiffness: 120,
    ratio: 0.75,
  );

  /// Flies [element] from [from] to [to].
  ///
  /// The element travels above everything, so it is never clipped by the
  /// surface it is leaving. It fades out over the last third of the flight,
  /// which is where the next surface takes it over.
  static Future<void> fly({
    required OverlayState? overlay,
    required Widget element,
    required Rect from,
    required Rect to,
    Duration duration = const Duration(milliseconds: 520),
  }) async {
    if (overlay == null) return;
    final done = Completer<void>();
    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => _Flight(
        from: from,
        to: to,
        duration: duration,
        onDone: () {
          if (!done.isCompleted) done.complete();
        },
        child: element,
      ),
    );
    overlay.insert(entry);
    // The spring decides when the flight is over; the cap is a safety net.
    await done.future.timeout(const Duration(milliseconds: 1400), onTimeout: () {});
    // The surface may already have gone; removing a dead entry would throw.
    if (overlay.mounted) {
      entry.remove();
    }
  }
}

/// The travelling element.
class _Flight extends StatefulWidget {
  final Rect from;
  final Rect to;
  final Duration duration;
  final VoidCallback onDone;
  final Widget child;

  const _Flight({
    required this.from,
    required this.to,
    required this.duration,
    required this.onDone,
    required this.child,
  });

  @override
  State<_Flight> createState() => _FlightState();
}

class _FlightState extends State<_Flight> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController.unbounded(
    vsync: this,
    value: 0,
  );

  @override
  void initState() {
    super.initState();
    _c.animateWith(
      SpringSimulation(
        SharedElementHandoff.spring,
        0,
        1,
        0,
        tolerance: const Tolerance(distance: 0.0008),
      ),
    ).whenCompleteOrCancel(() {
      if (mounted) widget.onDone();
    });
  }

  @override
  void dispose() {
    _c.dispose();
    // The surface closed before the flight landed. The hand-off is over, so
    // nothing is left waiting on it.
    widget.onDone();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, child) {
        final t = _c.value.clamp(0.0, 1.0);
        final rect = Rect.lerp(widget.from, widget.to, _c.value)!;
        // The element hands over over the last third of the flight.
        final fade = (1 - (_c.value - 0.66) / 0.34).clamp(0.0, 1.0);
        // It presses in slightly as it lands, the way a tap settles.
        final scale = 1 - 0.03 * t;
        return Positioned.fromRect(
          rect: rect,
          child: Opacity(
            opacity: fade,
            child: Transform.scale(scale: scale, child: child),
          ),
        );
      },
      child: widget.child,
    );
  }
}

/// Marks where a shared element will land.
///
/// A surface that wants to receive an element registers its slot here. When
/// nothing is registered the hand-off falls back to the middle of the screen,
/// where the work surfaces open.
class SharedElementSlot {
  SharedElementSlot._();

  static final Map<String, GlobalKey> _slots = {};

  /// Registers the slot a surface element lands in.
  static void register(String id, GlobalKey key) => _slots[id] = key;

  /// Removes a slot when its surface goes away.
  static void unregister(String id) => _slots.remove(id);

  /// The registered slot for [id], if one is showing.
  static GlobalKey? slotFor(String id) => _slots[id];

  /// Where the element should land for [id].
  static Rect destinationFor(String id, Size screen) {
    final key = _slots[id];
    final ctx = key?.currentContext;
    final box = ctx?.findRenderObject() as RenderBox?;
    if (box != null && box.hasSize && box.attached) {
      final topLeft = box.localToGlobal(Offset.zero);
      return topLeft & box.size;
    }
    // No slot: the work surfaces open in the middle of the screen.
    return Rect.fromCenter(
      center: Offset(screen.width / 2, screen.height / 2),
      width: 96,
      height: 96,
    );
  }
}