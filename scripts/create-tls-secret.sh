#!/usr/bin/env bash
# Create a self-signed certificate and store it as the wisecow-tls secret.
set -euo pipefail

HOST="${1:-wisecow.local}"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

openssl req -x509 -nodes -newkey rsa:2048 -days 365 \
  -keyout "$tmp/tls.key" -out "$tmp/tls.crt" \
  -subj "/CN=$HOST" -addext "subjectAltName=DNS:$HOST"

kubectl apply -f "$(dirname "$0")/../k8s/namespace.yaml"
kubectl -n wisecow create secret tls wisecow-tls \
  --cert="$tmp/tls.crt" --key="$tmp/tls.key" \
  --dry-run=client -o yaml | kubectl apply -f -
