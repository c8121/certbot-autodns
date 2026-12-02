#!/bin/bash
# Certbot manual-auth-hook: creates the _acme-challenge TXT record via the AutoDNS API.

# Create TXT Request
createReqFile="$(dirname "$0")/req/create-txt.xml"
if [ ! -f "$createReqFile" ] ; then
	echo "ERROR: Request file missing: $createReqFile"
	exit 1
fi

if [ -z "$CERTBOT_DOMAIN" ] ; then
  echo "ERROR: ENV var missing: \$CERTBOT_DOMAIN"
  exit 1
fi

if [ -z "$CERTBOT_VALIDATION" ] ; then
  echo "ERROR: ENV var missing: \$CERTBOT_VALIDATION"
  exit 1
fi

source "$(dirname "$0")/autodns-get-zone.sh"

request=$(<"$createReqFile")
request="${request//\{\{AUTODNS_CONTEXT\}\}/$AUTODNS_CONTEXT}"
request="${request//\{\{AUTODNS_USER\}\}/$AUTODNS_USER}"
request="${request//\{\{AUTODNS_PWD\}\}/$AUTODNS_PWD}"
request="${request//\{\{AUTODNS_ZONE_NAME\}\}/$zoneName}"
request="${request//\{\{AUTODNS_ZONE_NS\}\}/$zoneNs}"
request="${request//\{\{CERTBOT_DOMAIN\}\}/$CERTBOT_DOMAIN}"
request="${request//\{\{CERTBOT_VALIDATION\}\}/$CERTBOT_VALIDATION}"


echo "Create TXT record"

response=$(curl -X POST "$AUTODNS_API_URL" \
        -H "Content-Type: text/xml" \
        --data "$request")

echo "$response"

echo "Sleeping 20 seconds..."
sleep 20
