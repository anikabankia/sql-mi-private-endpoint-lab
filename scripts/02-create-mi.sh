#!/usr/bin/env bash
# Free-offer SQL MI (GP, Next-gen GPv2, 4 vCores, 64 GB), SQL Server 2022 update policy
set -euo pipefail
. "$(dirname "$0")/env.sh"
SUBNET_ID=$(az network vnet subnet show -g "$RG" --vnet-name "$VNET" -n "$MI_SUBNET" --query id -o tsv)
az sql mi create -g "$RG" -n "$MI_NAME" -l "$LOC" \
  -u "$MI_ADMIN_USER" -p "$MI_ADMIN_PASSWORD" \
  --subnet "$SUBNET_ID" --capacity 4 --tier GeneralPurpose --family Gen5 --storage 64 \
  --license-type LicenseIncluded --pricing-model Freemium --gpv2 true \
  --database-format SQLServer2022 --zone-redundant false \
  --public-data-endpoint-enabled false \
  --tags $TAGS --no-wait
echo "MI create submitted"
