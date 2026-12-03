#!/bin/bash
# Shared helper: checks dependencies (xpath, curl) and loads/validates the AutoDNS config file.

# Requires xpath, curl & dig
if ! command -v "xpath" >/dev/null 2>&1 ; then
	echo "ERROR: xpath is not installed"
	echo "Consider: sudo apt install libxml-xpath-perl"
	exit 1
fi

if ! command -v "curl" >/dev/null 2>&1 ; then
	echo "ERROR: curl is not installed"
	echo "Consider: sudo apt install curl"
	exit 1
fi

if ! command -v "dig" >/dev/null 2>&1 ; then
	echo "ERROR: dig is not installed"
	echo "Consider: sudo apt install dnsutils"
	exit 1
fi

# Configuration
config="$(dirname "$0")/config"
if [ ! -f "$config" ] ; then
	echo "ERROR: Config file not found: $config"
	echo ""
	echo "Create the config file '$config' with following content:"
	echo ""
	echo "AUTODNS_API_URL=\"https://gateway.autodns.com\""
	echo "AUTODNS_CONTEXT=4"
	echo "AUTODNS_USER=\"username\""
	echo "AUTODNS_PWD=\"actual-password\""
	echo "AUTODNS_ZONE_NAME=\"zone-name-to-create-txt.com\""
	echo "AUTODNS_CHECK_RESOLVERS=\"1.1.1.1 8.8.8.8\""
	echo "AUTODNS_PROPAGATION_TIMEOUT=300"
	echo "AUTODNS_PROPAGATION_INTERVAL=10"
	echo ""
	exit 1
fi

source "$config"
if [ -z "$AUTODNS_API_URL" ] ; then echo "ERROR: Missing config var AUTODNS_API_URL" && exit 1 ; fi
if [ -z "$AUTODNS_CONTEXT" ] ; then echo "ERROR: Missing config var AUTODNS_CONTEXT" && exit 1 ; fi
if [ -z "$AUTODNS_USER" ] ; then echo "ERROR: Missing config var AUTODNS_USER" && exit 1 ; fi
if [ -z "$AUTODNS_PWD" ] ; then echo "ERROR: Missing config var AUTODNS_PWD" && exit 1 ; fi
if [ -z "$AUTODNS_ZONE_NAME" ] ; then echo "ERROR: Missing config var AUTODNS_ZONE_NAME" && exit 1 ; fi
if [ -z "$AUTODNS_CHECK_RESOLVERS" ] ; then echo "ERROR: Missing config var AUTODNS_CHECK_RESOLVERS" && exit 1 ; fi

# Protect config
chmod go-rwx "$config"

