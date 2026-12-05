ARG BUILD_FROM=ghcr.io/linuxserver/baseimage-selkies:debiantrixie
FROM ${BUILD_FROM}

# Redeclare build args after FROM. Home Assistant's builder sets these.
ARG BUILD_ARCH=amd64
ARG BUILD_DATE
ARG BUILD_REF
ARG BUILD_VERSION=1.0.0
ARG BUILD_DESCRIPTION="Official Grok Bot desktop streamed into Home Assistant"

# Anysphere apt signing key. The fingerprint is checked at build and again
# before every install. https://downloads.cursor.com/keys/anysphere.asc
ARG GROKBOT_KEY_FINGERPRINT=380FF4BCDC34A4BD92A3565342A1772E62E492D6

# Selkies binds HTTP and HTTPS on SELKIES_ADDR. Loopback keeps those ports
# off the add-on network. This image publishes its own ingress and direct
# listeners in front of them. PIXELFLUX_WAYLAND=false is the Xvfb session,
# which does not need a GPU. START_DOCKER stays off: there is no Docker socket.
ENV TITLE="Grok Bot" \
    PUID=1000 \
    PGID=1000 \
    TZ=Etc/UTC \
    PIXELFLUX_WAYLAND=false \
    START_DOCKER=false \
    DISABLE_SUDO=true \
    CUSTOM_USER=desktop \
    CUSTOM_PORT=3000 \
    CUSTOM_HTTPS_PORT=3443 \
    SELKIES_ADDR=127.0.0.1 \
    SELKIES_ALLOWED_ORIGINS="*" \
    SELKIES_FRAME_ANCESTORS="'self'" \
    BROWSER=/usr/local/bin/default-browser \
    HOME=/config

RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        ca-certificates \
        chromium \
        curl \
        desktop-file-utils \
        fonts-dejavu-core \
        fonts-liberation \
        gnupg \
        libasound2t64 \
        libatk-bridge2.0-0 \
        libatk1.0-0 \
        libatspi2.0-0t64 \
        libayatana-appindicator3-1 \
        libcups2 \
        libdrm2 \
        libgbm1 \
        libgtk-3-0t64 \
        libnotify4 \
        libnss3 \
        libpango-1.0-0 \
        libsecret-1-0 \
        libx11-xcb1 \
        libxcomposite1 \
        libxdamage1 \
        libxfixes3 \
        libxkbcommon0 \
        libxrandr2 \
        libxshmfence1 \
        libxss1 \
        libxtst6 \
        libuuid1 \
        nginx \
        procps \
        shared-mime-info \
        xdg-utils \
    && rm -f /etc/nginx/sites-enabled/default \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/*

RUN curl -fsSL -o /usr/share/keyrings/anysphere.asc \
        https://downloads.cursor.com/keys/anysphere.asc \
    && mkdir -p /tmp/gnupg \
    && fpr="$(GNUPGHOME=/tmp/gnupg gpg --show-keys --with-colons /usr/share/keyrings/anysphere.asc \
        | awk -F: '/^fpr:/ { print $10; exit }')" \
    && test "$fpr" = "$GROKBOT_KEY_FINGERPRINT" \
    && GNUPGHOME=/tmp/gnupg gpg --dearmor < /usr/share/keyrings/anysphere.asc \
        > /usr/share/keyrings/anysphere.gpg \
    && chmod 644 /usr/share/keyrings/anysphere.asc /usr/share/keyrings/anysphere.gpg \
    && rm -rf /tmp/gnupg /config/.gnupg

COPY rootfs/ /

RUN chmod 755 \
        /usr/local/bin/default-browser \
        /usr/local/bin/grok-bot-run \
        /usr/local/bin/grokbot-configure-desktop \
        /usr/local/bin/grokbot-entrypoint \
        /usr/local/bin/grokbot-watchdog \
        /usr/local/bin/install-grokbot \
        /usr/local/bin/update-grokbot \
        /etc/s6-overlay/s6-rc.d/init-grokbot/run \
        /etc/s6-overlay/s6-rc.d/svc-grokbot-control/run \
        /etc/s6-overlay/s6-rc.d/svc-grokbot-proxy/run \
    && chmod 644 /etc/grokbot/settings.env /etc/grokbot/nginx.conf \
        /etc/grokbot/proxy-common.conf

LABEL \
    io.hass.name="Grok Bot" \
    io.hass.description="${BUILD_DESCRIPTION}" \
    io.hass.arch="${BUILD_ARCH}" \
    io.hass.type="addon" \
    io.hass.version="${BUILD_VERSION}" \
    org.opencontainers.image.title="Grok Bot" \
    org.opencontainers.image.description="${BUILD_DESCRIPTION}" \
    org.opencontainers.image.version="${BUILD_VERSION}" \
    org.opencontainers.image.revision="${BUILD_REF}" \
    org.opencontainers.image.created="${BUILD_DATE}" \
    org.opencontainers.image.licenses="MIT"

ENTRYPOINT ["/usr/local/bin/grokbot-entrypoint"]
