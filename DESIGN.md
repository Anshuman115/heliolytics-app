# Heliolytics design system: Thirty Dots

The source of truth for the app's look. The approved design lives in the Pen document `heliolytics-app.pen`. Its **Design system** page holds every token and component below, and the section pages hold all 830 screen states, each in light and dark. Every value on those screens is one of these tokens, and every repeated part is one of these components.

## Principles

- **Thirty dots.** The last 30 days as a 10 × 3 grid of dots is the signature motif. Use dots wherever a count, a progress or a history appears.
- **One hero per screen.** One big number or answer, then supporting detail.
- **One handwritten note per screen at most** (Caveat, accent text colour).
- **Concise.** Short labels, scannable rows, no paragraphs.
- **The accent follows the day.** A good day is lime, an off day is orange. The whole screen switches with the `state` theme axis.
- **Light and dark are equal.** Every screen ships in both.

## Themes

Two theme axes are applied per screen:

| Axis | Values | Changes |
|---|---|---|
| `mode` | `light`, `dark` | surfaces, text, dots, navigation |
| `state` | `good`, `off` | the accent colours `ac` and `acx` |

## Color

Bind every fill and stroke to a token. Never type a hex value.

| Token | Role | Light | Dark |
|---|---|---|---|
| `bg` | Page background | `#E3E9DE` | `#0F100E` |
| `card` | Card, sheet | `#FBF8F2` | `#1D1C19` |
| `well` | Tile, track, secondary button | `#EFEAE0` | `#2A2825` |
| `line` | Divider, grab handle | `#E4DED2` | `#2E2C28` |
| `ink` | Primary text and icons | `#161513` | `#F1EBDF` |
| `mut` | Secondary text | `#7A756B` | `#9B968B` |
| `dim` | Disabled, empty values | `#A6A196` | `#6E6A62` |
| `onac` | Text and icons on the accent | `#161513` | `#161513` |
| `dg` | Dot: good | `#161513` | `#EFE6D6` |
| `df` | Dot: fair ring | `#9A9488` | `#8E887D` |
| `dl` | Dot: low, empty | `#DCD6CA` | `#3A3733` |
| `nav` | Tab icon | `#7D8678` | `#6B675F` |
| `navon` | Active tab background | `#161513` | `#2E2C28` |

Accent, by day state:

| Token | Role | Good, light | Good, dark | Off, light | Off, dark |
|---|---|---|---|---|---|
| `ac` | Accent fill | `#D3F168` | `#D3F168` | `#F4A259` | `#F4A259` |
| `acx` | Accent text and icons | `#5A7A0C` | `#D3F168` | `#B5560F` | `#F4A259` |

For no fill, leave the fill out. Don't use a transparent colour.

## Typography

| Token | Family | Use |
|---|---|---|
| `font-sans` | Space Grotesk | everything |
| `font-hand` | Caveat | the one handwritten note |
| `font-mono` | Space Mono | codes, keys, raw values |

Weights: `fw-light` 300, `fw-regular` normal, `fw-medium` 500, `fw-semibold` 600, `fw-bold` 700.

### Text roles

| Token | px | Role |
|---|---|---|
| `fs-hero` | 96 | Hero number |
| `fs-display` | 86 | Big number |
| `fs-display-sm` | 64 | Detail hero |
| `fs-verdict` | 42 | Verdict word |
| `fs-display-xs` | 40 | Section number |
| `fs-h1` | 32 | Page title |
| `fs-h2` | 26 | Card number |
| `fs-hand` | 24 | Handwritten note |
| `fs-h3` | 22 | Sub-number |
| `fs-value-lg` | 21 | Large tile value |
| `fs-value` | 19 | Tile value |
| `fs-title` | 17 | Bar title |
| `fs-title-sm` | 16 | Button, date |
| `fs-body-lg` | 15 | Row label |
| `fs-body` | 14 | Body |
| `fs-label-plus` | 13.5 | Dense label |
| `fs-label` | 13 | Status |
| `fs-sm` | 12 | Pill, legend |
| `fs-caption` | 11 | Caption, in caps |
| `fs-xs` | 10 | Small label |
| `fs-tiny` | 9 | Tiny label |
| `fs-micro` | 8 | Chart axis |

**Number sizes** (`fs-num-<px>`) are for heroes and charts: 28, 30, 34, 36, 38, 44, 46, 48, 52, 54, 56, 58, 60, 62, 68, 72, 76, 80, 84 and 92.

**Tracking.**
- Captions are uppercase, with `ls-caps` (1.5).
- Large numbers are tracked tight, from about −1 to −5 depending on size.
- Letter-spacing and line-height are tuned per text and are not tokens.

## Radius

| Token | px | Typical use |
|---|---|---|
| `r-hair` | 1.5 | Sleep-strip segments |
| `r-bar` | 2 | Chart bars, grab handle |
| `r-bar-lg` | 3 | Thick bars |
| `r-xs` | 4 | Small marks |
| `r-sm` | 6 | Small tiles |
| `r-md` | 10 | Inputs |
| `r-lg` | 12 | Small verdict, compact signal |
| `r-toggle` | 13 | Toggle track |
| `r-tile` | 14 | Signal tile |
| `r-xl` | 16 | Large tiles |
| `r-button` | 18 | Buttons, icon buttons |
| `r-chip` | 20 | Verdict, nav tab |
| `r-card` | 26 | Cards |
| `r-screen` | 28 | Screen frame |
| `r-pill` | full | Pills, toasts, anything fully rounded |

The tokens `r-5`, `r-7`, `r-8`, `r-9`, `r-11`, `r-15`, `r-17`, `r-22`, `r-24` and `r-30` hold the exact radii some screens use. A radius of half the short side or more is a pill: use `r-pill`.

## Spacing

Gap and padding steps: `sp-1` through `sp-16` in 1 px steps, then `sp-18`, `sp-20`, `sp-22`, `sp-24`, `sp-26`, `sp-28`, `sp-32`, `sp-40` and `sp-64`. The token name is its pixel value. Most layouts use the even steps. Zero padding stays `0`.

## Layout

- **Screen:** 360 × 760, radius `r-screen`, background `bg`, vertical stack.
  - Padding 18 top and 16 on the other sides, so content is 328 wide.
  - Gap 10 between blocks.
- **Order:** top bar or back bar, then content, then the nav pinned last.
- **Card:** `card` fill, radius `r-card`, padding 18 × 20, gap 10, full width.
- **Sheet:** a card raised over a dimmed screen, with a grab handle on top.

## Components

Each component has named variants. Screens use instances and override only text, icons and width.

| Component | Variants | Anatomy |
|---|---|---|
| **Dot** | kind: good, fair, low, empty, today, pending | 20 px circles: <br>good = `dg` fill; fair = 2 px `df` ring; low = `dl` fill; empty = 1.5 px `dl` ring; <br>today = `ac` fill with a 2 px `ac` halo (28 px); pending = 2 px `acx` ring |
| **Nav** | tab: today, trends, you, none | 328 × 54 bar with three 52 × 40 tabs (house, grip, user, 22 px icons). <br>The active tab is `navon` with an `ac` icon; the others have `nav` icons |
| **Top bar** | kind: tab, today, trends, trends-entries, today-bell, day-start, evening-plan, today-edit, today-bell-edit, you-settings | Title (`fs-title-sm` bold) on the left. <br>On the right: an 8 px sync dot and a status (`fs-label` medium), plus that screen's entry buttons (bell, Start, Plan, + tag, Edit, Settings, Recaps, Board, Tag insights) |
| **Icon button** | style: card, ink | 36 px, radius `r-button`. <br>card = `card` fill with an `ink` icon; ink = `ink` fill with an `ac` icon |
| **Button** | style: primary, secondary × icon: yes, no | 48 high, full width, radius `r-button`, gap 8, label `fs-title-sm` bold, 18 px icon. <br>primary = `ac` with `onac`; secondary = `well` with `ink` |
| **Pill** | tone: accent, well, ink × icon: no, yes | Padding 6 × 12, radius `r-pill`, label `fs-sm` bold, 13 px icon. <br>accent = `ac`/`onac`; well = `well`/`ink`; ink = `ink`/`card` |
| **Verdict** | size: large, small | The lime answer chip next to the hero: `ac` fill with `onac` content. <br>large: radius 20, 28 px icon, `fs-verdict` word. small: radius 12, 15 px icon, `fs-title` word |
| **Signal** | tone: normal, accent, missing × size: regular, compact | A metric tile with a label and a value, in a row of equal widths. <br>normal = `well`; accent = `ac`/`onac`; missing = 1.5 px `df` outline (dashed when compact) with a `dim` "—". <br>regular: radius 14, `fs-caption` label, `fs-value` value; compact: radius 12, `fs-tiny` label, `fs-body-lg` value |
| **Toggle** | state: on, off | 42 × 26 track (`r-toggle`), 20 px knob. <br>on = `ac` track with an `onac` knob on the right; off = `well` track with a `dim` knob |
| **List row** | value: no, yes | 33 high, 1 px `line` divider on top (none on the first row), gap 10. <br>17 px `acx` icon, `fs-body` medium label, optional `fs-caption` `mut` value, 14 px `dim` chevron |
| **Banner** | kind: action | The problem strip at the top of a screen: `card` fill, radius 24. <br>A 42 px `ac` icon tile, a bold title over a `fs-caption` `mut` line, and an `ink` action pill |
| **Toast** | kind: plain | A dark pill above the nav: `ink` fill, radius `r-pill`, padding 12 × 18. <br>16 px `ac` icon, `fs-body` bold label in `bg` |
| **Grab handle** | kind: bar | 40 × 4, `line`, radius `r-bar` |

Captions, notes and big numbers are text styles, not components: Caption = `fs-caption` medium, caps, `ls-caps`, `mut`; Note = `font-hand` `fs-hand` semibold, `acx`; Big = a bold number style.

## Screen map

The screens are grouped into section pages:

| Page | Contents |
|---|---|
| Cover | Title and the entry-point examples |
| Design system | Foundations (tokens), components, patterns |
| Today | Today, Evening, moments (check-in, strap alert, your week), Edit Today, all metrics, gestures, edge states, Nudges, Nudge settings, Tags |
| Day details | Recovery, Night, Body, Stress, Day, Activity |
| Trends | Recovery, Sleep, Stress, HRV, resting HR, heart rate, SpO2, breathing and more metrics; year range |
| Health metrics | Energy, steps, heart points, active minutes, VO2 max, distance, regularity, your normal, compare, time to recover, breathing disturbances, habit age, recovery contributors, night vitals |
| Sleep | Adjust and delete sleep, sleep goal, what shaped the score, sleep plan, wind-down reminder, wake buzz, morning summary |
| Workouts | Sport chooser, ready, live modes, summary, edit, all workouts, route map, HR zones |
| Goals & recaps | Goals and bests, badges, recaps, celebration, share card, monthly recap |
| You & settings | You, profile, Cloud API, auth key, settings, preferences, appearance, backup, updates, data export, help |
| Strap | Strap, sync, band alerts and vibration patterns, diagnostics, logs, about, alarms, heart-rate alerts, off-body reminder, battery, wear, manage strap, upload queue |
| Setup | Welcome, about you, auth key, Bluetooth, permission, find strap, connect, first sync range |
| Widgets & notifications | Home-screen widgets, ways in (shortcuts), phone notifications |

Not designed: Health Connect, multiple languages, and large-screen layouts.
