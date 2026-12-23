#!/usr/bin/env bash
# PE test, step 1: private endpoint to the MI in a new subnet of the lab VNet (10.60.2.0/24). Prints the PE IP.
set -euo pipefail
. "$(dirname "$0")/env.sh"
MI_ID=$(az sql mi show -g $RG -n $MI_NAME --query id -o tsv)
az network vnet subnet create -g $RG --vnet-name $VNET -n snet-pe --address-prefixes 10.60.2.0/24 -o none
az network private-endpoint create -g $RG -n pe-sqlmi-lab -l $LOC --vnet-name $VNET --subnet snet-pe \
  --private-connection-resource-id "$MI_ID" --group-id managedInstance --connection-name pec-sqlmi-lab --tags $TAGS -o none
az network private-endpoint show -g $RG -n pe-sqlmi-lab --query "customDnsConfigs[0].ipAddresses[0] || ipConfigurations[0].privateIPAddress" -o tsv
az network private-endpoint show -g $RG -n pe-sqlmi-lab --query "{state:privateLinkServiceConnections[0].privateLinkServiceConnectionState.status,nicIp:networkInterfaces[0].id}" -o json
