FROM debian:13.6-slim

ENV DEBIAN_FRONTEND=noninteractive

# Install s6-overlay and supercronic
ADD https://github.com/just-containers/s6-overlay/releases/download/v3.1.6.2/s6-overlay-noarch.tar.xz /tmp/
ADD https://github.com/just-containers/s6-overlay/releases/download/v3.1.6.2/s6-overlay-x86_64.tar.xz /tmp/
ADD --chmod=755 https://github.com/aptible/supercronic/releases/download/v0.2.45/supercronic-linux-amd64 /usr/local/bin/supercronic

# Install OpenLDAP and dependencies
RUN apt-get update && apt-get install -y --no-install-recommends \
    slapd \
    slapd-contrib \
    ldap-utils \
    openssl \
    ca-certificates \
    xz-utils \
    && tar -C / -Jxpf /tmp/s6-overlay-noarch.tar.xz \
    && tar -C / -Jxpf /tmp/s6-overlay-x86_64.tar.xz \
    && rm /tmp/s6-overlay-noarch.tar.xz /tmp/s6-overlay-x86_64.tar.xz \
    && rm -rf /var/lib/apt/lists/* \
    && mkdir -p /var/run/slapd /docker-entrypoint-initdb.d /etc/supercronic \
    && chown -R openldap:openldap /var/run/slapd \
    && rm -rf /var/lib/ldap/* \
    && rm -rf /etc/ldap/slapd.d/*

# Add configuration files and scripts
COPY rootfs/ /

# Set permissions for scripts and service directories
RUN chmod +x \
    /etc/s6-overlay/scripts/configure-up.sh \
    /etc/s6-overlay/scripts/setup-up.sh \
    /etc/s6-overlay/scripts/backup.sh \
    /etc/s6-overlay/s6-rc.d/configure/up \
    /etc/s6-overlay/s6-rc.d/slapd/run \
    /etc/s6-overlay/s6-rc.d/slapd/finish \
    /etc/s6-overlay/s6-rc.d/setup/up \
    /etc/s6-overlay/s6-rc.d/backup/run \
    /etc/s6-overlay/s6-rc.d/backup/finish \
    /usr/local/bin/healthcheck.sh

# Set up volume mounts for persistent data          
VOLUME [ "/var/lib/ldap", "/etc/ldap", "/var/openldap/backup" ]

# Set up healthcheck for the container
HEALTHCHECK --interval=30s --timeout=10s --start-period=60s --start-interval=30s --retries=3 \
    CMD /usr/local/bin/healthcheck.sh

# Expose LDAP ports
EXPOSE 389 636

# Set the entrypoint to s6-overlay's init process
ENTRYPOINT ["/init"]