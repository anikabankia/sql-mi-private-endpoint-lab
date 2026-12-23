# Source me. Put SUBSCRIPTION_ID (and AZURE_CONFIG_DIR if you use a separate az profile) in secrets/passwords.env or export them first.
LAB_DIR="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")/.." && pwd)"; [ -f "$LAB_DIR/secrets/passwords.env" ] && . "$LAB_DIR/secrets/passwords.env"
export SUBSCRIPTION_ID=${SUBSCRIPTION_ID:?set SUBSCRIPTION_ID to your Azure subscription id}
export RG=rg-milink-multidb-lab
export LOC=centralus   # eastus2 refused SQL MI: "Provisioning is restricted in this region"
export VNET=vnet-milink-lab-cus
export MI_SUBNET=snet-sqlmi
export VM_SUBNET=snet-sqlvm
export MI_NAME=sqlmi-milink-multidb-lab
export VM_NAME=vm-sql2022-lab
export TAGS="purpose=milink-multidb-repro"
az account set --subscription "$SUBSCRIPTION_ID"
