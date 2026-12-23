#!/usr/bin/env bash
# SQL Server 2022 Developer on Windows Server 2022 (marketplace image), D4s_v5, in VM subnet.
# Standard public IP only for outbound internet (CU download); subnet NSG has no inbound internet rules.
set -euo pipefail
. "$(dirname "$0")/env.sh"
IMAGE=MicrosoftSQLServer:sql2022-ws2022:sqldev-gen2:latest
az vm create -g "$RG" -n "$VM_NAME" -l "$LOC" --image "$IMAGE" --size Standard_D4s_v5 \
  --admin-username "$VM_ADMIN_USER" --admin-password "$VM_ADMIN_PASSWORD" \
  --vnet-name "$VNET" --subnet "$VM_SUBNET" --nsg "" \
  --public-ip-sku Standard --public-ip-address pip-$VM_NAME \
  --private-ip-address 10.60.1.10 \
  --os-disk-size-gb 128 --storage-sku Premium_LRS \
  --tags $TAGS -o json
