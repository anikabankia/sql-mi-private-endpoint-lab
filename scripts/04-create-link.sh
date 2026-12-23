#!/usr/bin/env bash
# Create ONE multi-database MI link (LinkMode MultiDatabase) for all AG databases.
# Doc equivalent: az sql mi link create ... --link-mode MultiDatabase (needs CLI >= 2.90; local CLI is 2.81 and
# brew had no newer formula), so this uses the ARM REST API directly with an api-version that has properties.linkMode.
set -euo pipefail
. "$(dirname "$0")/env.sh"
API=${API:-2025-08-01-preview}
URI="https://management.azure.com/subscriptions/$SUBSCRIPTION_ID/resourceGroups/$RG/providers/Microsoft.Sql/managedInstances/$MI_NAME/distributedAvailabilityGroups/lab-sql-ag-dag?api-version=$API"
cat > /tmp/milink-body.json <<JSON
{ "properties": {
    "partnerAvailabilityGroupName": "LAB-SQL-AG",
    "instanceAvailabilityGroupName": "labmi-dv_ag",
    "partnerEndpoint": "TCP://10.60.1.10:5022",
    "instanceLinkRole": "Secondary",
    "failoverMode": "Manual",
    "seedingMode": "Automatic",
    "linkMode": "MultiDatabase",
    "databases": [ {"databaseName":"LabDB01"}, {"databaseName":"LabDB02"}, {"databaseName":"LabDB03"} ]
} }
JSON
az rest --method put --uri "$URI" --body @/tmp/milink-body.json -o json
