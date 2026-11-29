#!/usr/bin/env bash
# Builds the customer website (frontend) and the admin panel on the EC2 server
# and copies the finished files to /var/www/forever/site, where Nginx serves them.
#
#   website  -> https://<domain>/
#   admin    -> https://<domain>/admin/
#
# usage (from anywhere):  bash ~/FOREVER-EC2/deploy/build-frontends.sh
set -euo pipefail

DOMAIN="${DOMAIN:-forever-aman.duckdns.org}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SITE=/var/www/forever/site

# the Razorpay KEY ID is public (it is sent to every browser); take it from the backend's .env
RAZORPAY_KEY_ID="$(grep -E '^RAZORPAY_KEY_ID=' "$ROOT/backend/.env" | cut -d= -f2- || true)"

echo "==> writing frontend/.env and admin/.env (no secrets in them)"
printf 'VITE_BACKEND_URL=https://%s\nVITE_RAZORPAY_KEY_ID=%s\n' "$DOMAIN" "$RAZORPAY_KEY_ID" > "$ROOT/frontend/.env"
printf 'VITE_BACKEND_URL=https://%s\nVITE_BASE_PATH=/admin/\n' "$DOMAIN" > "$ROOT/admin/.env"

echo "==> building the website (frontend)"
cd "$ROOT/frontend"
npm ci
npm run build

echo "==> building the admin panel"
cd "$ROOT/admin"
npm ci
npm run build

echo "==> copying the built files to $SITE"
sudo mkdir -p "$SITE"
sudo rm -rf "$SITE"/*
sudo cp -r "$ROOT/frontend/dist/." "$SITE/"
sudo mkdir -p "$SITE/admin"
sudo cp -r "$ROOT/admin/dist/." "$SITE/admin/"

echo "==> done: website at https://$DOMAIN/  admin at https://$DOMAIN/admin/"
