# Grok Bot desktop for Home Assistant

A Home Assistant add-on that runs the official [Grok Bot](https://cursor.com/download/bot) Linux app in a browser-streamed desktop. Open it from the sidebar. The app stays signed in and running, including **Settings → Computer → Route traffic through this computer**, without leaving a PC on.

Home Assistant OS installs it from this git repository. The image does not contain Grok Bot. On first start the add-on downloads the current package from the vendor's signed apt repository (`https://downloads.cursor.com/aptrepo`) and keeps it, the login, and the browser profile in the add-on's data directory.

## Add the repository

In Home Assistant:

1. **Settings → Add-ons → Add-on store**
2. Overflow menu (⋮) → **Repositories**
3. Paste this URL and add it:

```text
https://origin.cursor.com/git/jerrit-pruyn/ha-addon-grokbot-desktop.git
```

4. Refresh the store, open **Grok Bot**, and install it.

This git repository is private. Home Assistant clones a repository with no login, so the store can read that URL only when the repository is reachable without your personal credentials. Share it from the repository settings, or push the same files to a git host your Home Assistant machine can clone. Until then, the store reports that it cannot clone the repository.

The first install builds the image on the Home Assistant host. That needs several GB of disk, and the host must reach `ghcr.io`, Debian, and `downloads.cursor.com`. amd64 and aarch64 are both supported; the vendor publishes a `grok-bot` package for each.

Details, the sign-in steps, and the routing switch are in [grokbot/DOCS.md](grokbot/DOCS.md).

## What is in here

```text
repository.yaml          add-on store index
grokbot/                 the add-on (config, image, docs)
  DOCS.md                install, sign-in, routing, security, troubleshooting
  config.yaml
  Dockerfile
  rootfs/                session, installer, ingress proxy
.github/workflows/ci.yml lint, shellcheck, amd64 smoke test, aarch64 image build
tests/smoke.sh           local check that the desktop and Grok Bot come up
```

## Prior work

The desktop is [linuxserver.io](https://www.linuxserver.io/)'s Selkies base image. Two projects were useful as references and are not copied into this tree:

- [dluxhu/grokbot-docker](https://github.com/dluxhu/grokbot-docker) showed a Selkies container that installs Grok Bot from the signed apt repository into the home volume. That repository has no license, so the installer and session scripts here are written for this add-on.
- [pit3k/ha-addon-grokbot-client](https://github.com/pit3k/ha-addon-grokbot-client) is a different add-on (local tunnel client, not the desktop app) and a useful example of add-on store layout and CI.
- [alexbelgium/hassio-addons](https://github.com/alexbelgium/hassio-addons) `webtop_kde` and [linuxserver/docker-webtop](https://docs.linuxserver.io/images/docker-webtop/) show Selkies desktops working behind Home Assistant Ingress.

Grok Bot is a product of xAI and Cursor. This add-on is not affiliated with them.

## License

The add-on files are MIT. See [LICENSE](LICENSE). Grok Bot itself is proprietary and is downloaded at runtime. The Selkies base image has its own license.
