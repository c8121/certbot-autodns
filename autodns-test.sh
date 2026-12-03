#!/bin/bash

CERTBOT_DOMAIN="$1"
if [ -z "$CERTBOT_DOMAIN" ] ; then
  echo "USAGE: $0 <domain>"
  exit 1
fi

CERTBOT_VALIDATION=$(openssl rand -hex 16)

echo ""
echo "### Set TXT: $CERTBOT_VALIDATION"

source "$(dirname "$0")/autodns-auth.sh"

echo ""
echo "Cleanup"
source "$(dirname "$0")/autodns-clean.sh"
