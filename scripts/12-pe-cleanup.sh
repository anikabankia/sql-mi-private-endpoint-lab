#!/usr/bin/env bash
# Remove everything the PE test added. Run only when told to.
set -euo pipefail
. "$(dirname "$0")/env.sh"
az network nsg rule delete -g $RG --nsg-name nsg-sqlvm-cus -n pe-test-deny-out-to-mi 2>/dev/null || true
az network nsg rule delete -g $RG --nsg-name nsg-sqlvm-cus -n pe-test-deny-in-from-mi 2>/dev/null || true
az network private-endpoint delete -g $RG -n pe-sqlmi-lab
az network vnet subnet delete -g $RG --vnet-name $VNET -n snet-pe
