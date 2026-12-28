# Tacoma Nights — Streamlabs Desktop Companion

Local Windows 11 companion for the Tacoma Nights 24-hour New Year's Eve broadcast.

**Current operating mode: manual-only.** The companion provides a local connection to Streamlabs Desktop so the operator can inspect scenes, switch scenes manually, and monitor Streamlabs connection/broadcast status. It does not run cue schedules, perform automatic scene changes, start or stop streams, or start or stop recordings.

The Automation Center's Highlight & Clip Capture Log is a separate browser-based production notebook. It stores manually entered highlight titles, source platforms, recording timecodes, edit assignments, statuses, replay links, and notes in that browser's local storage. The companion does not capture, edit, download, or publish clips. Export the highlight log CSV and include it in the dashboard's full session backup when preserving production notes.

The live output monitor in the Automation Center uses the viewer-facing YouTube, Twitch, and Kick players. **No virtual camera is required.** The companion does not provide or require video preview capture.

## Requirements

- Windows 11
- Streamlabs Desktop
- Node.js 20 or newer (LTS recommended)
- Streamlabs Desktop Remote Control enabled

## 1. Install Node.js

Install Node.js LTS from https://nodejs.org/ and reopen your terminal if prompted.

## 2. Enable Streamlabs Desktop Remote Control

1. Open Streamlabs Desktop.
2. Open Settings → Remote Control.
3. Open the QR-code/details view and choose Show details.
4. Copy the API token. Keep it private.
5. Confirm the port (normally 59650).

Never paste the token into GitHub, a public page, a cue-plan export, or a chat message. The companion keeps the token in memory and sends it only to Streamlabs on your own PC.

## 3. Install and start the companion

1. Extract this folder to a permanent location such as `C:\TacomaNightsCompanion`.
2. Double-click `INSTALL-AND-START.bat`.
3. Wait for the line showing `ws://127.0.0.1:8765`.
4. Leave the companion window open while using the Automation Center.

The companion binds only to `127.0.0.1` on this PC; it is not a LAN control server.

## 4. Connect the Automation Center

1. Open https://crowrulesentertainment-oss.github.io/tacomanights/new-years-eve-automation-center.html
2. In Streamlabs Desktop Connection, click **Check local companion**.
3. Enter your Streamlabs Remote Control token and port, then click **Connect Streamlabs**.
4. Confirm the scene list appears and the current scene is correct.
5. Use the dashboard's manual scene selector or Streamlabs Desktop itself when you want to change scenes.
6. Test scene changes before going live.

The local health endpoint is `http://127.0.0.1:8765/health`. The local WebSocket endpoint is `ws://127.0.0.1:8765`.

## Manual-only safety behavior

- Scene changes occur only after an explicit operator action.
- There is no cue scheduler, cue-plan runner, arm/disarm workflow, timed break return, or automatic scene rotation in this companion.
- Unsupported schedule, cue, arm, emergency, stream start/stop, and recording start/stop commands are rejected.
- A connection recovery never changes scenes or starts/stops a broadcast.
- If Streamlabs disconnects unexpectedly, the companion retries the connection with a backoff delay. After it reconnects, manually verify the active scene and all three platform streams.
- A manual disconnect disables automatic reconnection until the operator connects again.
- The companion does not control YouTube, Twitch, or Kick directly. Streamlabs Desktop remains responsible for multistream output.
- The companion does not guarantee continuous uptime. Keep the PC awake, Streamlabs Desktop running, the companion window open, and the network stable.

## Operating checklist

- Confirm Streamlabs Remote Control is enabled and the token is current.
- Connect the companion and verify the correct scene list.
- Verify audio, scene sources, overlays, and stream settings in Streamlabs.
- Confirm YouTube, Twitch, and Kick independently in the Automation Center.
- Keep the PC awake and monitor Streamlabs and the platform players during the event.
- Record highlight timecodes manually in the Automation Center's Highlight & Clip Capture Log.
- Export the highlight CSV and full session backup periodically.

## Troubleshooting

- **Cannot connect:** confirm Streamlabs Desktop is open, Remote Control is enabled, the token is current, and the port matches Streamlabs.
- **Scene not found:** refresh/reconnect to Streamlabs and choose an exact scene name, including punctuation and spaces.
- **Companion not detected:** confirm its window says it is listening on `127.0.0.1:8765`; then refresh the Automation Center.
- **Browser cannot reach the local companion:** use the current desktop browser over HTTPS and allow the browser's local-network access prompt if one appears.
- **Unexpected disconnect:** check Streamlabs Remote Control, the local companion window, and PC sleep/power settings. Reconnect and manually verify the scene and platform streams.
