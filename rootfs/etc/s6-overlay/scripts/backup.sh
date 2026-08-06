#!/command/with-contenv sh
SLAPD_DOMAIN=${SLAPD_DOMAIN:-intranet}

mkdir -p /var/openldap/backup
backup_file="/var/openldap/backup/$SLAPD_DOMAIN.ldif"

if slapcat > "$backup_file"; then
    echo "[backup] completed: $backup_file"
else
    echo "[backup] failed"
    exit 1
fi
