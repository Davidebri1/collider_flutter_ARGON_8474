# HIG Compliance Checklist — Collider (excluding Smart Gen)

Baseline: Apple Human Interface Guidelines (Typography, Layout, Color, Motion,
Accessibility, Touch targets, Spacing, Hierarchy, Dynamic Type, Materials).

## Typography
- [x] System sans throughout (SF Pro on Apple, system fallback elsewhere) — headerFamily/bodyFamily switched to SF Pro Display/Text.
- [x] Clear hierarchy: display → title → title2 → headline → body → summary → callout → footnote → caption → metaCaption.
- [ ] Dynamic Type scaling for all text (textScaler applied to TextPainter measurements).
- [ ] Minimum 11pt for readable body; no sub-9pt except ornaments.

## Layout & Spacing
- [x] 8pt spacing increments (VSpace: xs 8, sm 12, md 16).
- [x] Floating surfaces hold 16-24px from display edges.
- [x] No full-width stretching (overlays hug content).
- [ ] Consensus chip no longer overlaps composer (faded when card open).
- [ ] Tape pills no longer clip to <8px affordance on mobile.

## Materials
- [x] Dense specular glass with rim highlight (VMaterial).
- [x] No phantom/hologram glass.
- [x] No scrollbars or progress bars (R42).

## Motion
- [x] Spring-based card open/close (FocusCard).
- [x] All transitions on explicit cause (no movement without cause).
- [ ] Edge fades on scrollable lists (EdgeFade) — applied to card list and tape.

## Touch targets
- [x] Minimum 44×44 for tappable elements (VCircleButton, VPress).
- [ ] Verify all icon-only controls have labels (semantics).

## Color
- [x] Wallpaper visible at rest (no scrim).
- [x] One accent color per surface.
- [x] No purple/violet gradients on light backgrounds.

## Accessibility
- [ ] Reduce Motion respect (animations disabled when requested).
- [ ] VoiceOver labels on all controls.
- [ ] Contrast AA on all text.

## Wallpaper
- [x] Committed wallpaper always sharp (no ambient tease on resting plane).
- [x] Live frames at native resolution (1920 width).

## Remaining (not in this pass)
- Tier enforcement (R07, R08) — medium effort.
- Smart Gen field model — large, excluded per scope.
- Composer modes (R48) — large.
- Real auth/cloud (R02, R03) — medium.
- History batch multi-select (R52) — small.
- Composer focus blur (R65) — small.
- Zero-state guidance pill (R69) — small.
