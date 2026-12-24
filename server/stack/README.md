# Server stack

An own Supla server: Supla's official images with our own compose configuration
([ADR-0025](../../docs/adr/0025-own-supla-server-from-official-images-behind-caddy.md)).

**By itself it is not for a public address:** it brings no host, firewall or watch. [`../aws/`](../aws/README.md) has them
and runs this stack on AWS; follow that file there.

Run the commands below in `server/stack/`, unless a step says otherwise. They need Docker with the compose plugin
2.24 or newer, and `openssl`; [upgrades](#upgrades) also need the buildx plugin.

## What runs

| Service | What it does | Published |
| --- | --- | --- |
| `caddy` | Gets and renews the website's certificate, forwards to the cloud | 80, 443 |
| `supla-cloud` | Website and API | — |
| `supla-db` | MariaDB | — |
| `supla-server` | Device server and scheduler, for devices and apps | 2016 |

Data is in named volumes of the compose project `ostoja-server`. Docker restarts a service that stops, but not one that
is only unhealthy; `docker compose ps` shows the health and `docker compose logs <service>` the reason. A database that
is merely late is waited for without limit. One that answers without its tables makes the device server give up after
60 tries, about half an hour; then run `docker compose restart supla-server`.

## Settings

```bash
./new-env.sh supla.example.org     # the server's domain, without https://
```

It writes `.env` (mode 600, ignored by git) with random database passwords and application secret, and refuses to
overwrite one. [.env.example](.env.example) explains every setting. Never commit the server's domain, address or a
secret.

### Mail

Add to `.env`:

```bash
MAILER_DSN=smtp://user:password@smtp.example.org:587
SUPLA_MAILER_FROM=supla@example.org
```

URL-encode the user name and the password in `MAILER_DSN` (`@` is `%40`). `SUPLA_MAILER_FROM` may be left out; the
sender is then `supla@<domain>`, and a mail service that does not accept it refuses the mail. Without `MAILER_DSN` no
mail is sent, and a password reset still answers as usual.

## DNS

Give the domain an IPv4 (`A`) record only, no `AAAA` record: Supla's sign-in lock does not count IPv6 visitors, so
over IPv6 a password could be guessed without limit.

## First start

```bash
docker compose up -d --wait
```

The first start sets up the database and takes longer.

## The account

Sign-up is off, so create the account on the host. Use a random password of 32 characters: port 2016 has no lock on
wrong passwords, and the website's lock counts each address on its own, so only a long random password stops guessing.

```bash
openssl rand -hex 16               # 32 characters; put it in your password manager
docker compose exec -u www-data supla-cloud php bin/console supla:user:create you@example.org
```

Paste the password at the `Password:` prompt, which does not show it. Do not add it to the command: it would stay in
the shell history.

Protect the account's mailbox and the mail service with two-step sign-in: whoever reads the mailbox, or runs the mail
service, can reset the password.

## After connecting devices and apps

Close both registration windows on the server's website: the one for devices and the one for client apps. They are open
for a week by default, and while one is open, an unknown device or app is accepted on the account's e-mail address
alone.

## Upgrades

The versions are pinned, so security fixes arrive only when you upgrade. Watch the releases of
[supla-docker](https://github.com/SUPLA/supla-docker/releases), [Caddy](https://github.com/caddyserver/caddy/releases)
and [MariaDB](https://mariadb.org/mariadb/all-releases/), and read what changed in `supla-docker`: nothing takes it over
by itself.

**An upgrade cannot be undone without a backup.** Supla migrates its database by itself, only forwards, and the test
below starts from an empty one. Do not upgrade a server whose data matters without a tested backup and restore; on AWS
you take a snapshot before the update and, if it fails, restore it, both by hand ([`../aws/`](../aws/README.md#update)).

1. Change the images in `compose.yml`:
   - `supla-cloud` and `supla-server` together, as the pair one `supla-docker` release names;
   - the database image together with `DATABASE_VERSION`. Stay on MariaDB's 11.8 long-term series: 12.3.3 fails a
     fresh install, and a change of series needs more than new image versions;
   - a new digest for every new version (`docker buildx imagetools inspect <name:version>`);
   - the cloud image also in `test/compose.test.yml`.
2. Compare what our files replace or extend. A difference in the first command's output is a change to carry over to
   `supervisord-server.conf`, which replaces the image's file:

   ```bash
   file=/etc/supervisor/conf.d/supervisord.conf
   diff <(docker run --rm --entrypoint cat <old server image> $file) \
        <(docker run --rm --entrypoint cat <new server image> $file)
   ```

   `apache-proxy.conf` is added beside the image's Apache files. Check that they still set nothing of their own for
   `mod_remoteip` or the `X-Forwarded-` headers (today only two comment lines match):

   ```bash
   docker run --rm --entrypoint grep <new cloud image> -RniE 'remoteip|x-forwarded' \
       /etc/apache2/apache2.conf /etc/apache2/conf-enabled /etc/apache2/mods-enabled /etc/apache2/sites-enabled
   ```

3. Run `just server-test`. It starts from an empty database, so it does not show how existing data migrates.
4. Only then update the server. On AWS, push the commit and follow [Update](../aws/README.md#update). Elsewhere, bring
   the new files there and run `docker compose up -d --wait --force-recreate`. Without `--force-recreate`, a container
   stays as it is when only the content of a mounted file, such as `Caddyfile`, has changed.

## Testing

`just server-test` starts the stack under the project `ostoja-server-test` with made-up data, publishes no port and
removes everything at the end ([setup](../../docs/development-setup.md) §10). If the test is killed before it can clean
up, remove its leftovers, from the repository's root, with:

```bash
docker compose -p ostoja-server-test down --volumes --remove-orphans
```
