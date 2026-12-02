#!/bin/bash
# Certbot manual-cleanup-hook: removes the _acme-challenge TXT record via the AutoDNS API.

# Remove TXT Request
removeReqFile="$(dirname "$0")/req/remove-txt.xml"
if [ ! -f "$removeReqFile" ] ; then
	echo "ERROR: Request file missing: $removeReqFile"
	exit 1
fi

if [ -z "$CERTBOT_DOMAIN" ] ; then
  echo "ERROR: ENV var missing: \$CERTBOT_DOMAIN"
  exit 1
fi

source "$(dirname "$0")/autodns-get-zone.sh"

request=$(<"$removeReqFile")
request="${request//\{\{AUTODNS_CONTEXT\}\}/$AUTODNS_CONTEXT}"
request="${request//\{\{AUTODNS_USER\}\}/$AUTODNS_USER}"
request="${request//\{\{AUTODNS_PWD\}\}/$AUTODNS_PWD}"
request="${request//\{\{AUTODNS_ZONE_NAME\}\}/$zoneName}"
request="${request//\{\{AUTODNS_ZONE_NS\}\}/$zoneNs}"
request="${request//\{\{CERTBOT_DOMAIN\}\}/$CERTBOT_DOMAIN}"


echo "Remove TXT record"

response=$(curl -X POST "$AUTODNS_API_URL" \
        -H "Content-Type: text/xml" \
        --data "$request")

echo "$response"
