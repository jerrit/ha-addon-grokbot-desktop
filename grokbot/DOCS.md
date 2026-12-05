# Grok Bot desktop

The add-on runs the official Grok Bot Linux application in a small Linux desktop and streams that desktop into Home Assistant. Use it when **Route traffic through this computer** should stay on from the home network without leaving a Windows PC powered.

That switch only works while the real desktop app is running in a signed-in graphical session. The add-on keeps that session up across restarts. Closing the sidebar page does not stop the app.

## Install

1. **Settings → Add-ons → Add-on store → ⋮ → Repositories**.
2. Add the repository URL from the root README of this git repository.
3. Refresh the store and install **Grok Bot**.
4. Start the add-on. The first start builds the desktop image on the Home Assistant host, then downloads Grok Bot (about 120 MB) from `https://downloads.cursor.com/aptrepo`. The add-on log shows `install-grokbot: installed` when that finishes.
5. In the sidebar, open **Grok Bot**. The page is the streamed desktop, inside your existing Home Assistant login.

Home Assistant chooses amd64 or aarch64 from the host. Both are in this repository, and the vendor apt repository publishes `grok-bot` for both. The app is not stored in the image. It is unpacked into the add-on data directory, so an image update does not wipe the install or the login.

The host needs outbound HTTPS to `ghcr.io` (the desktop base image), Debian package mirrors, and `downloads.cursor.com`. It does not need the Docker socket, a GPU, or host networking.

## Options

| Option | Default | What it does |
| --- | --- | --- |
| Update Grok Bot when the add-on starts | on | On each start, download a newer signed package if the repository has one. The first start still installs Grok Bot when this is off. |
| Timezone | `Etc/UTC` | Clock in the desktop. Example: `America/Los_Angeles`. |
| Direct desktop password | empty | Username `desktop`. Protects only the optional direct HTTPS port. Leave it empty while that port is disabled. |
| Desktop resolution | `1280x720` | Size of the streamed desktop, `WIDTHxHEIGHT`. |

Changing options restarts the add-on. The login survives the restart.

### Direct HTTPS port

Ingress is the normal way in. The port **3001/tcp** is off until you set a host port on the add-on's **Network** page (for example `3001`).

Before you do that, set a direct desktop password and restart. The browser will warn about the add-on's self-signed certificate; that listener is separate from Home Assistant's certificate. Do not publish this port on the internet. Home Assistant Ingress already authenticates you, and it does not ask for the desktop password.

If the password is empty and the port is published, anyone who can reach that port gets the desktop with no extra login.

## First sign-in

Sign-in has to happen in the browser **inside** the streamed desktop. A browser on your laptop cannot hand the `grokbot://` link back to the app in the add-on.

1. Open **Grok Bot** in the sidebar. Wait until the Grok Bot window is visible. The first launch can take a minute after the download.
2. Choose **Sign in**. Chromium opens inside the desktop.
3. Sign in with the Cursor account that includes Grok Bot.
4. If Chromium asks to open a `grokbot` link, choose **Open**. The add-on sets Chromium as the handler and allows `cursor.com` / `cursor.sh` to open that protocol without a prompt; other login pages may still ask.

The login is stored in the add-on data, under `.config/Grok Bot` in the desktop home. It is still there after a restart or an add-on update.

Right-click the desktop for **Grok Bot**, **Update Grok Bot**, **Chromium**, and **Terminal**.

## Route traffic through this computer

1. In the Grok Bot window, open **Settings → Computer**.
2. Turn on **Route traffic through this computer**.

Leave the add-on running. The sidebar page can be closed. If Grok Bot crashes, the desktop starts it again within a few seconds. Stopping or restarting the add-on stops the route until the app is back.

Only one of your computers routes at a time. Turning the switch on here turns it off on the other computer (the Windows PC, a laptop, or another copy of the app). Turn the switch off on the machine you do not want to use, or shut that app down, before relying on this add-on.

The route is an outbound connection from Grok Bot to Cursor. The add-on uses the container's normal outbound network. It does not use the host network, and it does not need a port forwarded inbound for the route itself.

## Updates

With auto-update on, each add-on start checks the signed repository and installs a newer `grok-bot` if there is one, then the watchdog starts that version.

To update without restarting Home Assistant, use **Update Grok Bot** in the desktop menu (or the terminal command `update-grokbot`). The installer checks the repository signature, unpacks the package, and the watchdog relaunches the app.

The signing key is Anysphere's key from `https://downloads.cursor.com/keys/anysphere.asc`. Its fingerprint is `380FF4BCDC34A4BD92A3565342A1772E62E492D6`. The image refuses to install if the key in the image does not match. apt then checks the repository signature and the package hashes. A key change at the vendor means this add-on image has to be rebuilt with the new fingerprint.

If Grok Bot shows **Update required**, run **Update Grok Bot** or restart the add-on with auto-update on.

## Backups and secrets

The desktop home is the add-on data directory, mounted at `/config`. It holds:

| Path | Contents |
| --- | --- |
| `.local/opt/grok-bot/` | Installed Grok Bot builds |
| `.config/Grok Bot/` | Login and profile |
| `.config/chromium/` | Chromium profile used for sign-in |
| `ssl/` | Certificate for the direct port |

Home Assistant backups of this add-on include that login and the browser profile. Treat those backups as secrets: store them where you would store a password, and do not share them. The direct desktop password is also in the add-on options, which Home Assistant stores with the add-on.

The apt download cache is excluded from backups.

## Security

- **Ingress** is limited to Home Assistant's Supervisor (`172.30.32.2`) and to localhost inside the container. Other add-ons on the internal network are denied. Home Assistant has already checked your login.
- **Sidebar entry** is for administrators (`panel_admin`). The desktop is one signed-in Grok Bot session. Anyone who can open the page can use that session.
- **No Docker socket, no host network, no extra capabilities, no GPU device.** The desktop encodes on the CPU. Home Assistant does not give add-ons a larger `/dev/shm`, so Chromium and Grok Bot are started with `--disable-dev-shm-usage` and use `/tmp` (a memory disk on this add-on).
- The process supervisor in the image starts as root, because that is how the Selkies base image works. Grok Bot, Chromium, and the desktop session run as the unprivileged user `abc`. `sudo` in the desktop is disabled. **Update Grok Bot** asks a root helper to run the installer; it is not a general root shell.
- Grok Bot and Chromium are started with `--no-sandbox`. Their own sandbox needs privileges this container does not have, and Grok Bot's helper cannot start from its install path because that path contains a space. The container boundary is the sandbox. Do not expose the direct port to untrusted networks.
- The streamed page sends `frame-ancestors 'self'`, so Home Assistant can embed it and other sites cannot.

## How Ingress is wired

Home Assistant loads the desktop at `/api/hassio_ingress/<token>/` and strips that prefix before the request reaches the add-on. The Selkies page uses relative asset URLs and builds its WebSocket URL from the browser address, so the prefix is still on the browser's requests and is removed again on the way in. The add-on therefore serves the desktop at `/` and does not need a fixed subfolder. A fixed subfolder would break, because the ingress token changes.

Port 8099 is the ingress listener. Selkies itself listens on `127.0.0.1:3000` only. Port 3001 is a separate HTTPS proxy for the optional direct port.

## Troubleshooting

**The sidebar page is blank or spins.** Wait for the log line that the desktop port is open. Then reload the page. Confirm the add-on is started. A 403 in the log on port 8099 means the client was not the Supervisor; only Home Assistant's Ingress should be used for that port.

**The desktop opens and Grok Bot is missing.** The download may still be running, or `downloads.cursor.com` could not be reached. Read the add-on log for `install-grokbot`. In the desktop terminal, `grok-bot-run` prints the launch error. The watchdog log is `/config/.cache/grokbot/watchdog.log` inside the container.

**Sign-in never returns to Grok Bot.** Finish it in the Chromium window inside the desktop, and allow the `grokbot` link. A browser on another computer cannot complete this.

**Route traffic does not stay on.** Confirm the Grok Bot window is open in the desktop and the switch is on. If another computer of yours is also running Grok Bot with the switch on, that computer is the one routing. Stop the app there. Stopping this add-on also stops the route.

**Grok Bot exits and comes back.** That is the watchdog. It is what keeps the route up. Stop the add-on to stop the app.

**Direct port certificate warning.** Expected. The direct listener uses a certificate generated in the add-on. Prefer Ingress.

**Black screen or a tiny desktop.** Set the resolution to a size your browser can show, such as `1280x720`, and restart. Width and height should be multiples of 16 when you can choose them; the stream rounds to that grid.

**After an image update the menu or autostart looks old.** The add-on rewrites the session autostart on every start. The installed app and the login stay in add-on data.

## Uninstall

Uninstalling the add-on removes its data directory, including the Grok Bot login, unless that data is only in a backup. Turn off **Route traffic through this computer** first if you want a different computer to take the route.
