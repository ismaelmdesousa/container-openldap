# OpenLDAP Container Image

Unofficial container image for running OpenLDAP (`slapd`) on Debian, supervised
by [s6-overlay](https://github.com/just-containers/s6-overlay), with first-boot
provisioning and scheduled `slapcat` backups.

## Features

- `slapd` from Debian 13 (`trixie`), MDB backend
- Automatic first-boot configuration via `debconf` / `dpkg-reconfigure`
- Provisioning hooks from `/docker-entrypoint-initdb.d` (LDIF and shell)
- Scheduled backups with [supercronic](https://github.com/aptible/supercronic)
- Healthcheck over `ldapi:///`
- Container exits if `slapd` dies, so the restart policy takes over

## Quick start

```sh
cp .env.example .env
docker compose up -d
```

Verify the server is answering:

```sh
docker compose exec openldap ldapwhoami -Y EXTERNAL -H ldapi:///
```

Query it from the host (adjust the DN to your `SLAPD_DOMAIN`):

```sh
ldapsearch -x -H ldap://localhost:389 \
  -D "cn=admin,dc=intranet" -w admin \
  -b "dc=intranet" "(objectClass=*)"
```

## Configuration

All settings are environment variables. See [.env.example](.env.example).

| Variable | Default | Description |
| --- | --- | --- |
| `SLAPD_DOMAIN` | `intranet` | LDAP domain; becomes the base DN (`example.com` → `dc=example,dc=com`) |
| `SLAPD_ORGANIZATION` | `intranet` | Organization name stored in the root entry |
| `SLAPD_ADMIN_PASSWORD` | `admin` | Password for `cn=admin,<base DN>` |
| `SLAPD_DEBUG_LEVEL` | `0` | `slapd -d` debug level |
| `SLAPD_BACKUP_CRON` | `0 0 * * *` | Cron expression for the backup job |

These are read only on the **first** boot, when `/etc/ldap/slapd.d` is empty.
Changing them later has no effect on an existing database — the configure step
detects an existing config and exits early.

### Ports

| Port | Protocol |
| --- | --- |
| `389` | LDAP / StartTLS |
| `636` | LDAPS |

`slapd` listens on `ldap:///`, `ldaps:///` and `ldapi:///`. No certificate is
shipped with the image, so LDAPS on `636` only becomes usable after you add
`olcTLSCertificateFile`, `olcTLSCertificateKeyFile` and `olcTLSCACertificateFile`
to `cn=config` — for example through a `*.ldapmodify.config.ldif` provisioning
file (see below).

### Volumes

| Path | Contents |
| --- | --- |
| `/var/lib/ldap` | MDB database files |
| `/etc/ldap/slapd.d` | `cn=config` configuration tree |
| `/var/openldap/backup` | Generated LDIF backups |

Both `/var/lib/ldap` and `/etc/ldap/slapd.d` must be persisted together: the
database is useless without the configuration that describes it.

## Provisioning

Files placed in `/docker-entrypoint-initdb.d` are processed once, after `slapd`
is up and before the container is considered ready. The **file name suffix**
selects how each file is applied:

| Suffix | Command |
| --- | --- |
| `*.ldapadd.entry.ldif` | `ldapadd` bound as `cn=admin,<base DN>` |
| `*.ldapadd.config.ldif` | `ldapadd -Y EXTERNAL -H ldapi:///` (`cn=config`) |
| `*.ldapmodify.entry.ldif` | `ldapmodify` bound as `cn=admin,<base DN>` |
| `*.ldapmodify.config.ldif` | `ldapmodify -Y EXTERNAL -H ldapi:///` (`cn=config`) |
| `*.sh` | Executed directly |

Files are processed in shell glob order, so prefix them to control sequencing
(`01-ous.ldapadd.entry.ldif`, `02-users.ldapadd.entry.ldif`, …). If any file
fails, the container is terminated rather than left half-provisioned.

Completion is recorded in `/var/lib/ldap/.s6-setup-done`; delete that marker (or
the volume) to run provisioning again.

Mount the directory in `docker-compose.yml`:

```yaml
volumes:
  - ./initdb:/docker-entrypoint-initdb.d:ro
```

## Backups

A supercronic job runs [backup.sh](rootfs/etc/s6-overlay/scripts/backup.sh) on
the `SLAPD_BACKUP_CRON` schedule. It writes a full `slapcat` dump to
`/var/openldap/backup/<SLAPD_DOMAIN>.ldif`, **overwriting the previous file** —
there is no rotation or retention, so point the volume at storage that is
snapshotted or synced elsewhere if you need history.

Run one on demand:

```sh
docker compose exec openldap /etc/s6-overlay/scripts/backup.sh
```

Restore into an empty database (with `slapd` stopped):

```sh
docker compose exec openldap slapadd -l /var/openldap/backup/intranet.ldif
```

## Service topology

s6-overlay starts four services in dependency order:

```
configure (oneshot)  →  slapd (longrun)  →  setup (oneshot)  →  backup (longrun)
```

| Service | Type | Role |
| --- | --- | --- |
| `configure` | oneshot | Seeds `cn=config` on first boot; no-op if it already exists |
| `slapd` | longrun | The LDAP server; kills PID 1 on unexpected exit |
| `setup` | oneshot | Waits for `slapd`, then applies `/docker-entrypoint-initdb.d` |
| `backup` | longrun | supercronic, running the backup schedule |

## Building

```sh
docker compose build
```

The image pins s6-overlay `v3.1.6.2` and supercronic `v0.2.45`. Only `x86_64`
is built — the Dockerfile fetches the `s6-overlay-x86_64` and
`supercronic-linux-amd64` artifacts.

## License

The Apache-2.0 license for this repository applies only to the Dockerfiles,
scripts, workflows, documentation, and other files originally developed within
this project.

OpenLDAP remains subject to the OpenLDAP Public License. Other components
included in the image also remain subject to their respective licenses.

This project is not affiliated with, sponsored by, or officially maintained by
the OpenLDAP Foundation.
