#!/command/with-contenv sh
log() { echo "[$(date +'%Y-%m-%d %H:%M:%S')] [setup] $1"; }

SLAPD_ADMIN_PASSWORD=${SLAPD_ADMIN_PASSWORD:-admin}
SLAPD_DOMAIN=${SLAPD_DOMAIN:-intranet}

if [ -f /var/lib/ldap/.s6-setup-done ]; then
    log "already initialized, skipping"
    exit 0
fi

log "waiting for slapd..."
attempts=0
while [ $attempts -lt 10 ]; do
    sleep 2
    if ldapwhoami -Y EXTERNAL -H ldapi:/// >/dev/null 2>&1; then
        log "slapd is up"
        break
    fi
    attempts=$((attempts + 1))
done

if ! ldapwhoami -Y EXTERNAL -H ldapi:/// >/dev/null 2>&1; then
    log "slapd did not respond, finishing container"
    kill 1
    exit 1
fi

if [ -d "/docker-entrypoint-initdb.d" ]; then
    domain_dn=$(echo "$SLAPD_DOMAIN" | sed 's/\./,dc=/g; s/^/dc=/')
    bind="cn=admin,${domain_dn}"

    for file in /docker-entrypoint-initdb.d/*.ldif /docker-entrypoint-initdb.d/*.sh; do
        [ -f "$file" ] || continue
        case "$file" in
            *.ldapadd.entry.ldif)
                ldapadd -x -D "$bind" -w "$SLAPD_ADMIN_PASSWORD" -f "$file" ;;
            *.ldapadd.config.ldif)
                ldapadd -Y EXTERNAL -H ldapi:/// -f "$file" ;;
            *.ldapmodify.entry.ldif)
                ldapmodify -x -D "$bind" -w "$SLAPD_ADMIN_PASSWORD" -f "$file" ;;
            *.ldapmodify.config.ldif)
                ldapmodify -Y EXTERNAL -H ldapi:/// -f "$file" ;;
            *.sh)
                chmod +x "$file" && "$file" ;;
        esac
        if [ $? -ne 0 ]; then
            log "failed to process $file, finishing container"
            kill 1
            exit 1
        fi
        log "processed $file"
    done
fi

touch /var/lib/ldap/.s6-setup-done
log "setup complete"
