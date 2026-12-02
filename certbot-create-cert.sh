#!/bin/bash
# Requests a new certificate for a domain using the DNS-01 challenge with the AutoDNS hooks.
set -e

domain="$1"
if [ -z "$domain" ] ; then
  echo "USAGE: $0 <domain>"
  exit 1
fi

certbot certonly \
  --manual \
  --preferred-challenges=dns \
  --manual-auth-hook "$(dirname "$0")/autodns-auth.sh" \
  --manual-cleanup-hook "$(dirname "$0")/autodns-clean.sh" \
  -d "$domain"
