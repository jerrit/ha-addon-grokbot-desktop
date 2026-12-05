# Changelog

## 1.0.1

- Fix the app never installing: the package was unpacked into /tmp, which is mounted noexec, so the install check failed with "package layout has no /opt/Grok Bot/grok-bot". It is now staged under ~/.local/opt/grok-bot.

## 1.0.0

- First release. Streams the official Grok Bot Linux app in a Selkies desktop from the Home Assistant sidebar, installs it from the signed vendor apt repository, and restarts it if it exits.
