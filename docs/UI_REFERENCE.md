# UI Reference: Mobile Open-World HUD (Godot 4.3, 1280×720 landscape, Persian RTL)

Coordinates are fractions of the screen (x from the left, y from the top) and are anchor-relative. Sizes use **H** (screen height, 720 px at the reference resolution). Everything sits inside `DisplayServer.get_display_safe_area()`.

## 1. Why the GTA SA mobile HUD looks uncluttered
Source: Rockstar's default touch config (`TouchDefaultTabletWidescreen.cfg`, 640×448 space, scale values are half-extents) – github.com/Kronavarb/GTA-SA-iOS.
- **Contextual widgets.** Rockstar shipped "contextual control options to display buttons only when you need them." On foot you see move, look, attack and sprint. *Enter car* appears only near a vehicle. *Swap weapon* appears only with 2+ weapons. *Mission start* appears only inside a marker. In a vehicle the whole set swaps for steer, gas/brake, horn and camera.
- **Everything actionable is on the right edge, in one vertical column** (x≈0.94–0.95): phone y .28 → swap weapon .40 → enter car .55 → attack .69 → sprint .85 (large). Fire-alt sits one step inward at x .87, y .69. The thumb only slides vertically.
- **Info lives in the top corners.** The radar moved from bottom-left (PS2/PC) to **top-left** (x .08, y .17, ⌀≈0.20H) so the move stick can own the bottom-left. Status (clock, money, health, armour, weapon) is top-right: centre (0.875, 0.15), size about 0.22W × 0.18H. Help text and timers go top-centre.
- **The left half is an invisible floating stick.** Movement zone centre (0.14, 0.80), ⌀≈0.40H. The stick appears where the thumb lands (IGN review). The rest of the screen is a camera drag area.
- **Dark translucent icons, no labels, a radar you can resize.** Popular community mods shrink the HUD, which tells you the default reads as too big. Default to medium size and offer a size option.

## 2. Layout zones (landscape, safe-area anchored)
| Zone | Anchor | Centre (x,y) | Size | Notes |
|---|---|---|---|---|
| Move joystick (floating) | bottom-left | spawn on touch inside x 0–0.40, y 0.40–1.0; rest at (0.14,0.78) | base ⌀0.30H, knob ⌀0.13H | fade to 25% alpha when idle |
| Camera drag | whole screen minus controls | x 0.40–1.0 | – | right-thumb drag that misses a button = look |
| Primary action (attack/accelerate) | bottom-right | (0.90,0.76) | ⌀0.20H (144 px) | largest button |
| Secondary (jump/brake/sprint) | arc around primary | see §3 | ⌀0.14H | |
| Context slot (enter car, talk, buy, enter shop) | right, above arc | (0.80,0.46) | ⌀0.15H + icon pulse | **only when relevant** |
| Minimap | top-left | (0.10,0.17) | ⌀0.22H circular | tap → full map |
| Status (HP, money, wanted, weapon) | top-right | (0.86,0.10) | 0.26W × 0.14H | Persian digits, RTL text |
| Objective/help text | top-centre | (0.50,0.07) | ≤0.50W | auto-hide after 5 s |
| Menu / phone | top-right corner | (0.965,0.06) | 0.10H visual, 0.13H hit | hard to reach, so hard to hit by accident |
| Toasts | centre-top | (0.50,0.22) | – | never under the thumbs |

1280×720 px values: primary button 144 px, secondary 100 px, minimum hit 64 px (48 dp on xxhdpi ≈ 144 px physical, so scale with `content_scale`).

**RTL:** do not mirror the controls, because the stick stays under the left thumb. Mirror only the text, the order of menu tabs (first tab on the right) and progress fills.

## 3. Rules
1. **At most 5–6 active controls** at once, the Fortnite mobile guideline (dev.epicgames.com). Budget on foot: stick, attack, jump, sprint, plus 1 context button, plus menu.
2. **Context buttons:** show within 2.5 m or when facing the target. Fade in over 150 ms, slide 8 px, then pulse once. Hide 0.5 s after leaving range (hysteresis). One context slot only. When several targets compete, pick the nearest and change only the icon.
3. **Right-thumb arc.** Pivot at (0.97,1.0). Place controls on radius 0.30–0.38H at angles of about 200°, 235° and 270°. Primary sits nearest the pivot. Keep a 0.03H (≥8 dp) gap between buttons.
4. **Icon-only for in-game buttons.** Labels appear only on the context button's first 3 appearances (Persian, 0.035H font) and in menus.
5. **Opacity:** idle 45–55%, pressed 90% plus a 0.95 scale tap, disabled 20%. Use dark plates (#000 at 35%) under white icons.
6. **Hit area:** visual size plus 20%, never below 48 dp, and the hit areas of the primary buttons never overlap.
7. **Safe margins:** at least 0.04W from the side edges (beyond notch insets) and 0.04H from the bottom, to stay clear of the gesture bar.
8. **Settings:** let players change HUD scale (80–130%), opacity and button positions (GTA SA, PUBG and CODM all allow it).

## 4. Menus, pause and shop
- **Pause / phone:** a full-screen overlay with the world blurred behind it and **tabs along the top**, right to left in RTL: نقشه | مأموریت‌ها | آمار | تنظیمات. This is the pattern Genshin, PUBG and GTA use. Close (✕) sits top-left in RTL.
- **Shop inside the world:** a **bottom or side sheet** about 0.55H high (a side sheet takes 0.45W on the right side in RTL). The world stays visible and the player can leave with one tap. Show a grid of 3–4 columns. The buy button is ≥0.12H, at the bottom of the sheet, and never next to sell.
- **Two-tap rule:** shop, map and mission must each be reachable within 2 taps from gameplay.
- **Full map:** full-screen with pinch zoom. Legend filters sit on a side rail.
- List rows ≥56 dp. Ask for confirmation only on real-money or destructive actions.

## 5. City density for the open world
References: GTA SA uses 1 unit = 1 m. The state is 6×6 km and is said to be built at about 1:10 of the real districts (Rockstar, GameSpot Q&A; community data). The default carriageway lane is about 5 m (community gist, weak source), versus 3–3.3 m in real Tehran. In Tehran's detailed plan, grade-1 arterials are ≥20 m, grade-2 arterials ≥16 m, collectors ≥12 m, local streets 6–12 m, and highways 45 m. The grid spacing is about 100 m (MDPI 2022), with blocks like Gisha's 100×50 m. A 1931 rule set shop frontage at ≥3.5 m. Urban design guidance gives 60–90 m blocks for city centres.

**Recommended game scale (compressed about 0.6–0.7× real, as GTA does):**
| Element | Value |
|---|---|
| Block (centre) | 60–80 m × 40–60 m; up to 100 m in residential areas |
| Main street (خیابان) | 16–20 m (2+2 lanes of 3.5 m, 2.5 m sidewalks) |
| Local street | 10–12 m |
| Alley (کوچه) | 5–7 m, walk or motorbike only |
| Shop frontage | 5–7 m (scaled up from 3.5–6 m so it reads on a phone); 8–12 shops per main-street block side, but **only 1–2 enterable** |
| Building height | 2–6 floors (3.2 m per floor); height-to-street ratio about 0.5–1 |

**Pacing** (running at about 6 m/s, driving at about 15–20 m/s):
- Something interactive (NPC, vendor, vehicle or pickup) within **50 m** at any point.
- An enterable shop or service every **150–250 m** (about 2 blocks, or 30–40 s on foot).
- A landmark or mission hub every **400–600 m**; a district (محله) of about 500×500 m with one identity landmark.
- Main-street intersections every **80–120 m**, so the radar always shows a turn.
- Avoid dead stretches over **200 m** on foot or 30 s by car. Avoid more than 3 enterable doors in view at once (too cramped).
- Minimap zoom: on foot ≈150 m radius; in a car scale it up to ≈300 m.

## Sources
- Rockstar default touch layout: https://raw.githubusercontent.com/Kronavarb/GTA-SA-iOS/master/TouchDefaultTabletWidescreen.cfg
- Rockstar Newswire (contextual buttons): https://www.rockstargames.com/newswire/article/o349k55252497o
- Fortnite mobile design (5–6 controls): https://dev.epicgames.com/documentation/fortnite/designing-for-mobile-in-fortnite
- Thumb zones and 48 dp/8 dp; PUBG and Genshin zoning: https://gamedesign.gg/articles/mobile-game-ux-design
- Tehran street hierarchy (طرح تفصیلی): https://tka-eng.com/wp-content/uploads/tehran-detailed-design-1398.pdf
- Block sizes: https://cityyardstick.com/blog/how-big-is-a-city-block/ ; https://www.mdpi.com/2071-1050/14/12/7338
- GTA SA scale: https://gist.github.com/vincedark56/3839e5d737b977936c62578b9d784b8d ; https://www.gamespot.com/articles/grand-theft-auto-san-andreas-qanda-under-the-hood/1100-6126774/
