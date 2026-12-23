#!/usr/bin/env bash
# Network for MI link multi-DB lab: VNet, MI delegated subnet (NSG + route table), VM subnet (NSG)
set -euo pipefail
. "$(dirname "$0")/env.sh"

az group show -n "$RG" -o none 2>/dev/null || az group create -n "$RG" -l eastus2 --tags $TAGS -o none

az network vnet create -g "$RG" -n "$VNET" -l "$LOC" --address-prefixes 10.60.0.0/16 --tags $TAGS -o none

# --- NSGs and route table ---
az network nsg create -g "$RG" -n nsg-sqlmi-cus -l "$LOC" --tags $TAGS -o none
az network nsg create -g "$RG" -n nsg-sqlvm-cus -l "$LOC" --tags $TAGS -o none
az network route-table create -g "$RG" -n rt-sqlmi-cus -l "$LOC" --tags $TAGS -o none

MI_CIDR=10.60.0.0/24
VM_CIDR=10.60.1.0/24

# MI subnet NSG (per managed-instance-link-preparation: inbound 5022 + 11000-11999 from SQL Server, outbound 5022 to SQL Server)
az network nsg rule create -g "$RG" --nsg-name nsg-sqlmi-cus -n allow-link-in-from-sqlvm --priority 200 \
  --direction Inbound --access Allow --protocol Tcp --source-address-prefixes $VM_CIDR \
  --destination-address-prefixes $MI_CIDR --destination-port-ranges 5022 11000-11999 1433 -o none
az network nsg rule create -g "$RG" --nsg-name nsg-sqlmi-cus -n allow-link-out-to-sqlvm --priority 200 \
  --direction Outbound --access Allow --protocol Tcp --source-address-prefixes $MI_CIDR \
  --destination-address-prefixes $VM_CIDR --destination-port-ranges 5022 11000-11999 -o none

# VM subnet NSG: inbound 5022 from MI subnet; outbound 5022, 11000-11999, 1433 to MI subnet
az network nsg rule create -g "$RG" --nsg-name nsg-sqlvm-cus -n allow-link-in-from-sqlmi --priority 200 \
  --direction Inbound --access Allow --protocol Tcp --source-address-prefixes $MI_CIDR \
  --destination-address-prefixes $VM_CIDR --destination-port-ranges 5022 11000-11999 -o none
az network nsg rule create -g "$RG" --nsg-name nsg-sqlvm-cus -n allow-link-out-to-sqlmi --priority 200 \
  --direction Outbound --access Allow --protocol Tcp --source-address-prefixes $VM_CIDR \
  --destination-address-prefixes $MI_CIDR --destination-port-ranges 5022 11000-11999 1433 -o none

# --- Subnets ---
az network vnet subnet create -g "$RG" --vnet-name "$VNET" -n "$MI_SUBNET" --address-prefixes $MI_CIDR \
  --network-security-group nsg-sqlmi-cus --route-table rt-sqlmi-cus \
  --delegations Microsoft.Sql/managedInstances -o none
az network vnet subnet create -g "$RG" --vnet-name "$VNET" -n "$VM_SUBNET" --address-prefixes $VM_CIDR \
  --network-security-group nsg-sqlvm-cus -o none

az network vnet subnet list -g "$RG" --vnet-name "$VNET" -o table
