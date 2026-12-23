#!/usr/bin/env bash
# PE test, step 3: simulate a SQL Server that can reach the MI ONLY through the private endpoint.
# on  = deny all traffic between the VM subnet and the MI subnet (both directions); the PE subnet stays reachable.
# off = remove the deny rules (the link should reconnect).
set -euo pipefail
. "$(dirname "$0")/env.sh"
case "${1:?on|off}" in
on)
  az network nsg rule create -g $RG --nsg-name nsg-sqlvm-cus -n pe-test-deny-out-to-mi --priority 100 --direction Outbound --access Deny \
    --protocol '*' --source-address-prefixes 10.60.1.0/24 --destination-address-prefixes 10.60.0.0/24 --destination-port-ranges '*' -o none
  az network nsg rule create -g $RG --nsg-name nsg-sqlvm-cus -n pe-test-deny-in-from-mi --priority 100 --direction Inbound --access Deny \
    --protocol '*' --source-address-prefixes 10.60.0.0/24 --destination-address-prefixes 10.60.1.0/24 --destination-port-ranges '*' -o none
  echo "PE-only mode ON";;
off)
  az network nsg rule delete -g $RG --nsg-name nsg-sqlvm-cus -n pe-test-deny-out-to-mi
  az network nsg rule delete -g $RG --nsg-name nsg-sqlvm-cus -n pe-test-deny-in-from-mi
  echo "PE-only mode OFF";;
esac
