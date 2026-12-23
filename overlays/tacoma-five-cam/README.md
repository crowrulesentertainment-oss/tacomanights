# Tacoma Nights — The 253 Broadcast (Five-Camera Overlay)

A 1920×1080 Streamlabs Desktop browser overlay with a separate Mission Control page. No generated image assets are required.

## Files
- \`overlay.html\` — transparent broadcast graphics and camera-frame guides; top Browser Source.
- \`background.html\` — permanent Port of Tacoma / Mount Rainier photographic background; bottom Browser Source.
- \`control.html\` — separate Mission Control page.
- \`five-cam.css\` and \`five-cam.js\` — styling, clock, state and controls.

## Streamlabs source order (bottom to top)
1. **TN — TACOMA WATERFRONT BG** — Browser Source: background.html, 1920×1080.
2. **TN — HOST CAMERA** — webcam, positioned to fill HOST frame.
3. **TN — GUEST 01 CAMERA** — Collab Cam feed, positioned to fill GUEST 01.
4. **TN — GUEST 02 CAMERA** — Collab Cam feed, positioned to fill GUEST 02.
5. **TN — GUEST 03 CAMERA** — Collab Cam feed, positioned to fill GUEST 03.
6. **TN — GUEST 04 CAMERA** — Collab Cam feed, positioned to fill GUEST 04.
7. **TN — 253 GRAPHICS OVERLAY** — Browser Source: overlay.html, 1920×1080, transparent.

The background is deliberately a separate source. The overlay has transparent camera apertures; do not place the scenic photo inside the overlay or it would cover the webcam sources.

## Camera positions (1920×1080)
- Guest 01: x=96, y=172, w=560, h=315
- Host: x=680, y=172, w=560, h=315
- Guest 02: x=1264, y=172, w=560, h=315
- Guest 03: x=388, y=572, w=560, h=315
- Guest 04: x=972, y=572, w=560, h=315

In Streamlabs, set each Browser Source to 1920×1080. Transform each camera source to its matching x/y/width/height. The HTML only draws frame guides and nameplates; it does not capture or reposition webcams.

## Mission Control
Add control.html as a second Browser Source in the same Streamlabs scene:
- Name it **TN — 253 MISSION CONTROL**.
- Set its dimensions to 1120×900.
- Keep the source active (do not enable “Shutdown source when not visible”).
- Move its position outside the 1920×1080 canvas (for example X=2200, Y=0) so the panel does not appear on the program output.
- Right-click that source in Streamlabs and choose **Interact** to open its controls.
- Keep the control source loaded while the show is running.

Change participant names, topic, ticker, live/recording label, frame visibility, spotlight, lower thirds and breaking banner. The control page synchronizes with overlay.html using BroadcastChannel and localStorage when both pages run in Streamlabs' browser environment. If you use an external browser instead, the browser storage/channel may be isolated from Streamlabs; use the Streamlabs Browser Source + Interact method above for reliable same-environment control.

## Published URLs
- Overlay: https://crowrulesentertainment-oss.github.io/tacomanights/overlays/tacoma-five-cam/overlay.html
- Background: https://crowrulesentertainment-oss.github.io/tacomanights/overlays/tacoma-five-cam/background.html
- Mission Control: https://crowrulesentertainment-oss.github.io/tacomanights/overlays/tacoma-five-cam/control.html

## Photo attribution
The background references Wikimedia Commons, “Mount Rainier overlooking the Port of Tacoma” by Broran28, dedicated to the public domain by its author. It is loaded through Wikimedia's Special:FilePath endpoint. The browser source requires internet access. If it fails, download a properly licensed Tacoma waterfront photo and host it locally, then replace the URL in background.html.

## Notes
- The live clock uses America/Los_Angeles time.
- Spotlight and hide/show controls style frame graphics only. Hide the corresponding Streamlabs source to remove an actual webcam.
- Use headphones for every remote guest and test each audio source before recording.
