# Tacoma Nights — Streamlabs Desktop Companion

Local Windows 11 companion for manual scene control in Streamlabs Desktop. It does not run cue schedules or automatic scene changes.

## Requirements
- Windows 11
- Streamlabs Desktop
- Node.js 20 or newer (LTS recommended)
- Streamlabs Desktop Remote Control enabled

## 1. Install Node.js
Install Node.js LTS from https://nodejs.org/ and restart your terminal if prompted.

## 2. Enable Streamlabs Desktop Remote Control
1. Open Streamlabs Desktop.
2. Open Settings → Remote Control.
3. Open the QR-code/details view and choose Show details.
4. Copy the API token. Keep it private.
5. Confirm the port (normally 59650).

Never paste the token into GitHub, a public page, a cue-plan export, or a chat message.

## 3. Install the companion
1. Extract this folder to a permanent location such as C:\TacomaNightsCompanion.
2. Double-click INSTALL-AND-START.bat.
3. Wait for the line showing ws://127.0.0.1:8765.
4. Leave the companion window open during the broadcast.

The companion listens only on 127.0.0.1 (this PC), not on your network.

## 4. Connect the Automation Center
1. Open https://crowrulesentertainment-oss.github.io/tacomanights/new-years-eve-automation-center.html
2. Find Windows companion connection.
3. Paste the Streamlabs Remote Control token into the password field and click Connect Streamlabs.
4. Confirm that your Streamlabs scenes appear.
5. Choose the exact Main Program and Standby scene names from the scene list.
6. Click Send cue plan. Fix any scene-name mismatch before continuing.
7. Test a scene while NOT live.
8. Click Arm automation only after verifying the cue plan and scenes.

The token is sent over the local loopback connection and held in memory only. This companion does not write it to disk.

## Safety behavior
- Manual-only operation: there is no arm state and no scheduled cue runner.
- The Automation Center includes an eight-item broadcast preflight. Its Arm Automation button stays disabled until all checks are confirmed and the companion is connected; confirmations are saved in that browser.
- Scene names are validated against Streamlabs before arming.
- A failed cue attempts the configured Standby scene, then disarms.
- Break cues automatically restore the configured Main Program scene after the cue duration.
- Cues more than 10 minutes late are skipped.
- Disarm stops future scheduled scene changes.
- Emergency stop halts all scheduled automation.
- Restore main program disarms first, then switches to Main Program.
- Scheduled automation, cue-plan loading and automatic scene switching are disabled. Use the dashboard's manual scene selector or Streamlabs directly.\n- The companion does not start or stop the livestream or recording.

## Operating notes
- Keep Streamlabs Desktop and the companion running.
- Prevent Windows sleep/hibernation and automatic restart during the event.
- Test all scenes and audio routes before going live.
- The cue plan runs locally after it has been sent and armed; the browser tab can be closed.
- If Streamlabs restarts or disconnects, reconnect the companion and verify the scene list. No schedule needs to be resent or re-armed.
- The companion probes Streamlabs every 15 seconds. If the connection appears stuck, it closes the stale connection and retries with backoff (up to 30 seconds).
- The browser dashboard also monitors companion heartbeats. A reconnect never automatically re-arms scene automation; verify the live scene and schedule first.

## Troubleshooting
- Cannot connect: confirm Remote Control is enabled, the token is current, and the port matches Streamlabs.
- Scene not found: names must match exactly, including punctuation and spaces.
- Companion not detected: confirm its window says it is listening on 127.0.0.1:8765; refresh the Automation Center.
