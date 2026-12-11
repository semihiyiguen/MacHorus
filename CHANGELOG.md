# Changelog

## 1.0.32

Mostly performance. New:

- **How often the menu bar shows new values** (Settings → Features): 1, 2, 3, 5 or 10 s, default 3 s. Each step shows how much CPU MacHorus needs in the background with it: measured on this Mac, otherwise estimated from the measured step. 1 s is marked "not recommended". The menu bar keeps its step while the panel is open too; the panel itself stays at 2 s.
- **"SELF" menu bar block** (MacHorus itself): MacHorus' own CPU, selectable like the other values.
- **ⓘ icons** open their explanation on click.
- **Clipboard shortcut can be ⇧⌘V:** a third choice next to ⌃⌘V and ⌥⌘V (gear in the clipboard card); a note says it then replaces "Paste and Match Style" in other apps. The card only shows the shortcut now; recording one by key press did not react and is gone, a shortcut recorded earlier keeps working.
- **Temperatures every 6 s** instead of every 4 s (about 40 sensors per reading). Unchanged values and the uptime (only when its text changes) no longer trigger a redraw.

Fixed:

- **The panel closed on the first scroll** when it was opened from the menu bar and not clicked yet.
- **App icon at the bottom left** comes from the bundle's own icon file; right after a rebuild macOS sometimes showed a blank document.

Performance (looks unchanged):

- **No CPU spike on the first opening:** the clipboard search no longer takes the focus when the panel opens (a look-alike button until clicked); macOS loaded the Writing Tools UI for it each time (~400 ms CPU) and kept a caret blinking. First opening 534 → ~340 ms CPU.
- **Scrolling and pointer moves over the panel:** while the page scrolls or the pointer moves over the panel, the panel gives up the keyboard focus (AppKit otherwise reset the pointer on every move, costly with an enlarged or coloured pointer); 0.4 s later it has it back, so Esc and ⌘1–4 work as before, and typing in a text field keeps the focus. 360 pt of scrolling 87 → 24 ms (wide panel 115 → 40 ms).
- **Continuous page scrolling** (bench, 40 pt per frame): ~26 % → ~16 % CPU. Whether a widget is visible no longer recomputes the whole page (hiding only after 1 s), and live values are not redrawn while scrolling but reused as a ready image.
- **Process list only while it is visible:** when no widget that shows processes (the list, "Top users") is in the visible part of the page, process sampling and `nettop` pause; nothing is cleared, scrolling to it samples at once (macOS 15+). Compact Monitor open: 19 → 14.5 ms CPU per second.
- **Scrolling inside cards (process list) cheaper:** the fade at the bottom is recomputed only when "more below" changes, not on every frame; continuous scrolling 25–30 % → 12–17 %.
- **Sound per app:** the watchdog that checks standing taps no longer reads the process list on the main thread (it blocked it for about 50 ms every 3 s).
- **Network list:** `scutil` (VPN names) runs only when the tunnel changes, not every 3 s.
- **Opening and closing cheaper:** the menu bar image is drawn once as a bitmap (macOS redraws its copy on every opening and closing and laid out the text again each time); the panel size is measured only when switching compact/expanded instead of on every layout pass.
- **Day to day:** 30 h running with the menu bar at 3 s: 11 min 35 s CPU, ~0.6 % on average.

## 1.0.31

- **Much lower CPU with the panel open:** values no longer slide in with an animated number transition. That transition is drawn by the CPU with a blur on every refresh and cost 7–15% CPU on the Monitor page; now 0.5–2%.

## 1.0.30 – first public release

- **Overview:** this Mac at a glance (model, macOS, uptime, restart advice, pending updates), load as colored rings, clipboard history, sound and microphones.
- **Monitor:** CPU (cores, P/E), memory like Activity Monitor, GPU, temperatures and fans, disk with largest folders on request, network per app, VPN, battery, processes with sort switch, filters and safe quit.
- **Tools:** keep awake, network check, pending Munki and macOS updates, attached displays and devices, drives with safe eject, printers with stuck-job cancel, listening ports.
- **Sound:** overall volume, sound per app, mute all microphones, switch input and output devices.
- **Menu bar:** selectable live values next to the eye, alerts for lasting load, heat, memory pressure, full disk and empty battery.
- **Widgets:** every page arranged like widgets on a phone, compact and expanded panel.
- English and German; no admin rights, no account, nothing sent.
