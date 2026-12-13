# Changelog

## 1.1.0 (13 December 2026)

**New**
- **Per-app dial (Apps tab).** Give an app its own dial job, for example scroll in Safari, skip tracks in Music, zoom in Preview. While that app is in front its job replaces the sidebar's. Common apps get a sensible job suggested when you add them.
- **Spin speed.** A fast spin runs scroll, zoom, arrow, seek, brush and brightness steps 2–3× per click. Turn it off under Settings.
- **Battery in the menu bar.** The icon can show the lower earbud's or the case's battery.
- **Low-battery warning.** A notification when an earbud or the case reaches 15%.
- **Launch at login**, under Settings.
- **No certificate needed.** Without the self-signed identity, `make-app.sh` signs ad-hoc with an identifier-only requirement, which usually keeps the Accessibility permission across rebuilds.

**Look and feel**
- Every dial job has its own colour, and the whole window glides to the colour of what the dial does right now. A label next to the buds' name names the current job.
- A light sweeps around the dial in the direction you turn, a ring of the new colour bursts out when the job changes, and the on-screen try button for that direction lights up.
- Tabs slide in from the side you move towards; numbers roll; the sidebar selection slides between rows. With Reduce Motion on, all of these become simple fades.
- Warnings use their own red, amber and green, and each battery has a five-dot level gauge.
- The Reconnect tab is now **Settings** (reconnect shortcuts plus the new general options).

**Fixes**
- The "Previous app" icon was blank.
- `cmfdial snapshot` no longer crashes or overwrites your saved settings.
- `make-app.sh` is executable again in a fresh clone.

**Docs**
- README rewritten; Bluetooth protocol notes in [docs/PROTOCOL.md](docs/PROTOCOL.md).

## 1.0

First version: remap the CMF Buds Pro 2 case dial's rotation to app, window, desktop or tab switching, track skipping, scrolling, seeking, zoom, undo/redo, brightness or a shell command; map single, double and triple presses; Nothing-style window with battery, volume and live case view; reconnect shortcuts; edit the buds' controls; command-line tools.
