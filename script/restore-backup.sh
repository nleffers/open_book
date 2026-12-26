#!/usr/bin/env bash
# Restores a backup into a temporary database on your Mac, checks that it can be read, and deletes the database again (#30). It touches
# nothing else: not your development databases, and not the servers. To restore onto a server, see docs/backups.md.
#
# Run it from the repo, with the environment the backup is from, the file, and the key that decrypts it:
#   script/restore-backup.sh staging ~/Downloads/2027-01-05T080000Z.dump.age ~/open-book-backups.key
#
# It needs Docker, age, and the environment's config/credentials/<environment>.key, which decrypts the chapters.
set -euo pipefail

die() {
  printf 'Error: %s\n' "$*" >&2
  exit 1
}

[ $# -eq 3 ] || die "give it the environment, the backup and the key"
environment=$1 backup=$2 key=$3
case "$environment" in staging | production) ;; *) die "the environment is staging or production" ;; esac
[ -f "$backup" ] || die "there's no file at $backup"
[ -f "$key" ] || die "there's no key at $key"
[ -f "config/credentials/$environment.key" ] || die "there's no config/credentials/$environment.key"

container="open_book-restore-$$"
password=$(openssl rand -hex 16)
trap 'docker rm --force --volumes "$container" > /dev/null 2>&1 || true' EXIT

echo "==> Starting a temporary Postgres"
docker run --detach --name "$container" --env POSTGRES_USER=open_book --env POSTGRES_PASSWORD="$password" \
  --env POSTGRES_DB="open_book_$environment" --publish 127.0.0.1::5432 postgres:18 > /dev/null
# Over TCP, because while it's setting itself up, it only answers on its socket.
for _ in $(seq 60); do
  docker exec "$container" pg_isready --quiet --host 127.0.0.1 --username open_book && break
  sleep 1
done
port=$(docker port "$container" 5432/tcp | head -1 | cut -d: -f2)

echo "==> Restoring $(basename "$backup")"
age --decrypt --identity "$key" "$backup" |
  docker exec --interactive "$container" pg_restore --username open_book --dbname "open_book_$environment" --no-owner --exit-on-error

echo "==> Reading every chapter"
# The password is only this database's, so nothing here can reach another one.
env -u DATABASE_URL RAILS_ENV="$environment" DB_HOST=127.0.0.1 PGPORT="$port" OPEN_BOOK_DATABASE_PASSWORD="$password" RAILS_LOG_LEVEL=fatal \
  bin/rails runner script/check-restore.rb

echo "==> It works. Deleting the temporary database"
