#!/bin/bash
# Shared helper: queries AutoDNS for the configured zone and sets $zoneName and $zoneNs.

# Zone Request: Get zone data
getReqFile="$(dirname "$0")/req/zone-data.xml"
if [ ! -f "$getReqFile" ] ; then
	echo "ERROR: Request file missing: $getReqFile"
	exit 1
fi

source "$(dirname "$0")/autodns-common.sh"

request=$(<"$getReqFile")
request="${request//\{\{AUTODNS_CONTEXT\}\}/$AUTODNS_CONTEXT}"
request="${request//\{\{AUTODNS_USER\}\}/$AUTODNS_USER}"
request="${request//\{\{AUTODNS_PWD\}\}/$AUTODNS_PWD}"
request="${request//\{\{AUTODNS_ZONE_NAME\}\}/$AUTODNS_ZONE_NAME}"

zoneData=$(curl -X POST "$AUTODNS_API_URL" \
	-H "Content-Type: text/xml" \
	--data "$request")

zoneName=$(echo "$zoneData" | xpath -q -e 'response/result/data/zone/name/text()')
zoneNs=$(echo "$zoneData" | xpath -q -e 'response/result/data/zone/system_ns/text()')

echo "Zone: name=\"$zoneName\", ns=\"$zoneNs\""

if [ -z "$zoneName" ] ; then
	echo "ERROR: Failed to get zone name"
	exit 1
fi

if [ -z "$zoneNs" ] ; then
	echo "ERROR: Failed to get zone ns"
	exit 1
fi

