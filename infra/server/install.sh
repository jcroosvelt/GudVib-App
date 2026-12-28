#!/usr/bin/env bash
# Installs or updates the API on an Ubuntu server. Run as root; safe to run again.
# The settings, secrets included, are read from standard input as KEY=value lines
# and kept in .env, readable by root only. Nothing secret is printed.
set -euo pipefail
cd "$(dirname "$0")"

declare -A set_to=()
while IFS='=' read -r key value; do
  [ -n "$key" ] && set_to[$key]=$value
done

need() {
  if [ -z "${set_to[$1]:-}" ]; then
    echo "Missing setting: $1" >&2
    exit 1
  fi
}
for key in API_DOMAIN DATABASE_URL AUTH_TOKEN_SECRET PIN_PEPPER; do need "$key"; done
for key in AUTH_TOKEN_SECRET PIN_PEPPER; do
  if [ "${#set_to[$key]}" -lt 32 ]; then
    echo "$key must be at least 32 characters" >&2
    exit 1
  fi
done

# Docker to run the server, and the system's security updates installed by themselves.
packages=()
docker compose version >/dev/null 2>&1 || packages+=(docker.io docker-compose-v2)
dpkg -s unattended-upgrades >/dev/null 2>&1 || packages+=(unattended-upgrades)
if [ "${#packages[@]}" -gt 0 ]; then
  apt-get update -qq
  DEBIAN_FRONTEND=noninteractive apt-get install -y -qq "${packages[@]}" >/dev/null
fi

# The Ubuntu images of Oracle refuse everything but SSH until told otherwise.
if iptables -S INPUT 2>/dev/null | grep -q -- '-j REJECT'; then
  for port in 80 443; do
    iptables -C INPUT -p tcp --dport "$port" -j ACCEPT 2>/dev/null ||
      iptables -I INPUT -p tcp --dport "$port" -j ACCEPT
  done
  if command -v netfilter-persistent >/dev/null; then netfilter-persistent save >/dev/null; fi
fi

# Neon: the direct address, the pooled one refuses the server's time limit.
database=${set_to[DATABASE_URL]/-pooler./.}

umask 077
{
  for key in DATABASE_URL AUTH_TOKEN_SECRET PIN_PEPPER GOOGLE_CLIENT_IDS CORS_ORIGINS; do
    value=${set_to[$key]:-}
    [ "$key" = DATABASE_URL ] && value=$database
    case $value in *\'*) echo "$key must not contain a quote" >&2 && exit 1 ;; esac
    printf "%s='%s'\n" "$key" "$value"
  done
  echo "NODE_ENV=${set_to[NODE_ENV]:-production}"
  echo "TRUST_PROXY_HOPS=1"
  # Hourly, so that the free database can sleep between two visits.
  echo "PURGE_INTERVAL_SECONDS=3600"
  echo "ENABLE_API_DOCS=false"
} >.env

export API_DOMAIN=${set_to[API_DOMAIN]}
docker compose build --quiet api
docker compose run --rm -T api node_modules/.bin/node-pg-migrate up -m migrations
docker compose up -d --remove-orphans
docker image prune -f >/dev/null
echo "Installed."
