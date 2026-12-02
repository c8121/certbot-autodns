#!/bin/bash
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
