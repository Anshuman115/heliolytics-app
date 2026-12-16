# Heliolytics design system: Thirty Dots

The app's design tokens are maintained in [`tool/design_tokens.json`](tool/design_tokens.json) and generated into `lib/app/core/theme/tokens/td_tokens.g.dart`. The JSON file is the source of truth; token values are not duplicated here.

## Principles

- **Thirty dots.** The last 30 days as a 10 × 3 grid of dots is the signature motif. Use dots wherever a count, progress or history appears.
- **One hero per screen.** One big number or answer, then supporting detail.
- **One handwritten note per screen at most.**
- **Concise.** Short labels and scannable rows.
- **The accent follows the day.** An on day is lime; an off day is orange.
- **Light and dark are equal.** Every screen ships in both modes.

The approved design lives in the Pen document `heliolytics-app.pen`. Its Design system page contains the token and component definitions; its section pages contain the screen designs.
