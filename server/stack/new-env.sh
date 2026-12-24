#!/usr/bin/env bash
# Writes the settings file with random secrets: new-env.sh <domain> [file]
set -euo pipefail
export LC_ALL=C

domain=${1:-}
file=${2:-$(dirname "$0")/.env}
label='[A-Za-z0-9]([A-Za-z0-9-]*[A-Za-z0-9])?'
if ! [[ $domain =~ ^$label(\.$label)*$ ]]; then
    echo "usage: new-env.sh <domain> [file]; the domain without scheme, port, path or spaces" >&2
    exit 64
fi

umask 077
database=$(openssl rand -hex 16)
root=$(openssl rand -hex 16)
app=$(openssl rand -hex 32)

# noclobber: an existing file or a symlink is refused, so only a file made here is ever removed.
set -C
exec 3> "$file"
cat >&3 <<END || { rm -f "$file"; exit 1; }
SUPLA_HOST_ADDRESS=$domain
DATABASE_PASSWORD=$database
DATABASE_ROOT_PASSWORD=$root
APP_SECRET=$app

# Add the mail settings here; .env.example explains them.
#MAILER_DSN=
#SUPLA_MAILER_FROM=
END
echo "Wrote $file"
