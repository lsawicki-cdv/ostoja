#!/usr/bin/env bash
# Writes the settings file with random secrets: new-env.sh <domain> [file]
set -euo pipefail
export LC_ALL=C

domain=${1:-}
file=${2:-$(dirname "$0")/.env}
if ! [[ $domain =~ ^[A-Za-z0-9.-]+$ ]]; then
    echo "usage: new-env.sh <domain> [file]; the domain without scheme, port, path or spaces" >&2
    exit 64
fi

umask 077
database=$(openssl rand -hex 16)
root=$(openssl rand -hex 16)
app=$(openssl rand -hex 32)

new=$(mktemp "$file.XXXXXX")
trap 'rm -f "$new"' EXIT
cat > "$new" <<END
SUPLA_HOST_ADDRESS=$domain
DATABASE_PASSWORD=$database
DATABASE_ROOT_PASSWORD=$root
APP_SECRET=$app

# Add the mail settings here; .env.example explains them.
#MAILER_DSN=
#SUPLA_MAILER_FROM=
END
# A link appears complete and never replaces an existing file.
ln -T "$new" "$file"
echo "Wrote $file"
