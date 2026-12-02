#!/bin/bash
# Renews all certificates and runs an optional deploy.sh if at least one was renewed.
set -e

flagFile="/tmp/certbot-renewed"
if [ -f "$flagFile" ] ; then
  echo "Remove flag file from previous run: '$flagFile'"
  rm -f "$flagFile"
fi

certbot renew \
  --deploy-hook "touch $flagFile"

if [ -f "$flagFile" ] ; then

  deployScript="$(dirname "$0")/deploy.sh"
  if [ ! -f "$deployScript" ] ; then
    echo "At least one cert has been renewed."
    echo "If you want to take action in such case,"
    echo "create the script '$deployScript'."
    echo "It will be executed after renewal of at least one cert."
  else
    source "$deployScript"
  fi

  rm -f "$flagFile"
fi