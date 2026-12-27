# Use — design system

## 1. Design character

Fresh, optimistic, premium, rounded, visual, and calm. Playful elements belong
in onboarding and empty states; date and destructive states stay direct.

## 2. Spacing and geometry

- Base unit: 8 pt.
- Screen gutter: 16 pt.
- Card spacing: 12 pt.
- Major section spacing: 32 pt.
- Minimum target: 44 × 44 pt.
- Card radius: 16–20 pt.
- Sheet radius: 24 pt.
- Full pills use maximum radius.

## 3. Home screen

### Hero

- Full-bleed photo.
- 45–50% of initial viewport.
- Dark-to-transparent upper-third scrim.
- Transparent-to-background lower-third transition.
- Bundled optimized images for beta.

### Top controls

- Hamburger: top-left, 22 pt, white, 44 pt target, 20 pt inset.
- Local avatar: top-right, 36–40 pt, gradient initials.
- Status pill: cream/off-white, dark text, concise count or state.

The avatar does not imply an account.

### Headline

- Bottom-left of hero.
- Condensed uppercase grotesk.
- 40–52 pt.
- Tight line height.
- White.
- Supporting line 16–18 pt.

### Content sheet

- White.
- 24 pt upper corners.
- Approximately 16 pt overlap.
- First row: icon and label left, status pill right.

### Primary CTA

- Black full-width pill.
- 56–60 pt high.
- White bold left-aligned text.
- Embedded dark-grey trailing circle and white arrow.
- Contextual rather than always duplicating scan.

## 4. Bottom navigation

- Four destinations: Home, Storage, Meals, Insights.
- Floating capsule 16 pt from sides and safe-area-adjusted bottom.
- 64–72 pt high.
- Native frosted material with roughly 70–75% white base.
- Active nested green-tinted glass pill.
- 24–26 pt line icons and 10–11 pt labels.
- Separate 56 pt black or dark-glass scan button.
- Reduce Motion changes morphing to a simple fade/state swap.

## 5. Colors

### Neutrals

| Token | Value |
|---|---|
| Background | `#FAFAF8` |
| Surface | `#FFFFFF` |
| Text primary | `#1A1A1A` |
| Text secondary | `#6B6B6B` |
| CTA black | `#111111` |
| Glass | `rgba(255,255,255,0.70)` |
| Active glass | `rgba(76,175,80,0.12)` |

### Semantics

| State | Main | Tint |
|---|---|---|
| Fresh | `#4CAF50` | `#4CAF501F` |
| Use soon | `#FFB020` | `#FFB0201F` |
| Past recommendation | `#FF4B4B` | `#FF4B4B1F` |
| Frozen context | `#4FC3F7` | `#4FC3F71F` |

Color is never the only state indicator.

## 6. Typography

| Role | Style |
|---|---|
| Hero | Bold condensed uppercase, 40–52 pt |
| Section | Bold geometric sans, 22–26 pt |
| Body/list | Regular–medium geometric sans, 14–16 pt |
| Button | Bold 15–16 pt, slight tracking |
| Countdown | Bold tabular 13–14 pt |
| Supporting | Regular 13–15 pt |

Prefer system fonts to reduce size and preserve accessibility.

## 7. Icons

- Rounded line icons.
- 1.5–2 pt visual stroke.
- Bottom navigation 24–26 pt.
- Category icons 20–22 pt in 36–40 pt tinted containers.
- Freshness mark 14–16 pt.
- Prefer SF Symbols when suitable.

## 8. Shared components

### Standard card

- Surface white.
- 16–20 pt radius.
- 16 pt padding.
- Subtle shadow equivalent to `0 4 12 rgba(0,0,0,0.06)`.

### Filter pill

- Horizontal scroll.
- 8 pt vertical and 16 pt horizontal padding.
- Active black with white text.

### Expiry badge

- Semantic pill.
- Bold tabular countdown.
- Full VoiceOver description.

### Secondary CTA

- Solid green.
- Darker green lower edge approximately 3 pt.
- Pressed state compresses the edge.

### Selection row

- 14 pt radius.
- Colored icon container.
- Selected tint and 1.5 pt border.

### Progress bar

- 8–10 pt full-radius track.
- Textual accessible value.

### Mascot speech bubble

- White.
- Grey 1.5 pt border.
- Rounded rectangle and short tail.
- Non-critical guidance only.

## 9. Mascot

- Rounded organic green body.
- Large white oval eyes and black pupils.
- One orange or yellow accessory.
- Flat vector style.
- Use only for onboarding, empty states, and occasional tips.
- Never use for safety warnings, destructive confirmation, or dense data UI.

## 10. Storage module

### Zone selector

Horizontal rounded cards containing:

- Thumbnail or illustration.
- Bold zone label.
- Item count.
- Optional urgent marker.

### Zone detail

- Responsive two or three columns.
- Item cards approximately 4:5.
- Image or illustration top.
- Semi-transparent lower strip.
- Name and expiry badge.
- Count badge when grouped.

Image fallback:

1. Approved cached product thumbnail.
2. Bundled category illustration.
3. Generic package illustration.
4. Text fallback.

## 11. Recipe module

- Horizontal wide cards approximately 16:10.
- Image roughly top 70%.
- White label strip.
- Bold recipe name.
- Green match pill such as `5/6`.
- Optional urgent-ingredient line.
- Section title 22–24 pt and grey See All link.

## 12. Motion

Use:

- Navigation-pill movement.
- Drag lift.
- Haptic successful drop.
- Small badge crossfade.
- Secondary-button compression.
- Native sheet motion.

Avoid continuous mascot motion, excessive bounce, and animation that delays
interaction.

## 13. Accessibility

- Dynamic Type.
- VoiceOver.
- Reduce Motion.
- Increase Contrast.
- Bold Text.
- 44 pt targets.
- Non-color state labels.
- List alternative.
- Accessible move actions.
- Glass becomes more opaque when required.
- Hero typography may clamp to preserve controls and meaning.

## 14. Asset budget

- Reuse vector category illustrations.
- Avoid per-item full-resolution photography.
- Bundle a small optimized hero set.
- Cache remote thumbnails with a strict cap.
- Core functionality must not depend on image downloads.
