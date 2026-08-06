#!/command/with-contenv sh
if [ -d "/etc/ldap/slapd.d" ] && [ "$(ls -A /etc/ldap/slapd.d 2>/dev/null)" ]; then
    exit 0
fi

SLAPD_ADMIN_PASSWORD=${SLAPD_ADMIN_PASSWORD:-admin}
SLAPD_ORGANIZATION=${SLAPD_ORGANIZATION:-intranet}
SLAPD_DOMAIN=${SLAPD_DOMAIN:-intranet}

echo "slapd slapd/no_configuration boolean false"              | debconf-set-selections
echo "slapd slapd/password2 password ${SLAPD_ADMIN_PASSWORD}"  | debconf-set-selections
echo "slapd slapd/password1 password ${SLAPD_ADMIN_PASSWORD}"  | debconf-set-selections
echo "slapd shared/organization string ${SLAPD_ORGANIZATION}"  | debconf-set-selections
echo "slapd slapd/domain string ${SLAPD_DOMAIN}"               | debconf-set-selections
echo "slapd slapd/backend select MDB"                          | debconf-set-selections
echo "slapd slapd/purge_database boolean false"                | debconf-set-selections
echo "slapd slapd/move_old_database boolean true"              | debconf-set-selections
if ! dpkg-reconfigure -f noninteractive slapd; then
    echo "[configure] dpkg-reconfigure failed, finishing container"
    kill 1
    exit 1
fi
