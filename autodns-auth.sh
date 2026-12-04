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

# Wait until public resolvers return the new TXT value.
# Queries the certificate name, so the CNAME delegation is followed as Let's Encrypt does.
recordName="_acme-challenge.$CERTBOT_DOMAIN"
timeout="${AUTODNS_PROPAGATION_TIMEOUT:-300}"
interval="${AUTODNS_PROPAGATION_INTERVAL:-10}"

echo "Initial waiting $interval seconds for propagation of $recordName..."
sleep "$interval"

if [ -z "$AUTODNS_CHECK_RESOLVERS" ] ; then
  echo "No external resolvers configured (AUTODNS_CHECK_RESOLVERS), will not check & wait again."
  exit 0
fi

echo "Waiting for $recordName on resolvers $AUTODNS_CHECK_RESOLVERS (timeout ${timeout}s)..."

elapsed=0
while true ; do
	missing=""
	for resolver in $AUTODNS_CHECK_RESOLVERS ; do
	  echo "> dig $recordName @$resolver"
	  answer=$(dig +short TXT "$recordName" "@$resolver")
    echo "> [$resolver] $(echo "$answer" | tr '\n' ' ')"
		if ! grep -qxF "\"$CERTBOT_VALIDATION\"" <<< "$answer" ; then
			missing="$missing $resolver"
		fi
	done

	if [ -z "$missing" ] ; then
		echo "TXT record visible on all resolvers after ${elapsed}s"
		break
	fi

	if [ "$elapsed" -ge "$timeout" ] ; then
		echo "ERROR: TXT record not visible after ${timeout}s on:$missing"
		exit 1
	fi

	echo "Not yet on:$missing (${elapsed}s)"
	sleep "$interval"
	elapsed=$((elapsed + interval))
done
