#!/command/with-contenv sh

set -eu

ldapwhoami -Y EXTERNAL -H ldapi:///
