#!/usr/bin/env bash
# ARM helper for the MI link (distributedAvailabilityGroups), api 2025-08-01-preview (CLI 2.81 can't see multi-DB links).
# Usage: e2e-link.sh get|delete <name>   |   e2e-link.sh put <name> <partnerAG> <db1,db2>
set -euo pipefail
. "$(dirname "$0")/env.sh" >/dev/null
API=2025-08-01-preview; op=$1; name=$2
URI="https://management.azure.com/subscriptions/$SUBSCRIPTION_ID/resourceGroups/$RG/providers/Microsoft.Sql/managedInstances/$MI_NAME/distributedAvailabilityGroups/$name?api-version=$API"
case $op in
get) az rest --method get --uri "$URI" -o json;;
delete) az rest --method delete --uri "$URI" -o json;;
put)
  dbs=$(echo "$4" | tr ',' '\n' | sed 's/.*/{"databaseName":"&"}/' | paste -sd, -)
  body=$(mktemp); cat > "$body" <<JSON
{ "properties": { "partnerAvailabilityGroupName": "$3", "instanceAvailabilityGroupName": "${MI_NAME}_AG",
  "partnerEndpoint": "TCP://10.60.1.10:5022", "instanceLinkRole": "Secondary", "failoverMode": "Manual",
  "seedingMode": "Automatic", "linkMode": "MultiDatabase", "databases": [ $dbs ] } }
JSON
  az rest --method put --uri "$URI" --body @"$body" -o json; rm -f "$body";;
esac
