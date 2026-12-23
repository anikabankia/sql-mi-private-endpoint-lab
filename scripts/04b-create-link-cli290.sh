#!/usr/bin/env bash
# Doc command (managed-instance-link-extend-availability-group, Azure CLI tab), run with Azure CLI 2.90.0 from a venv:
#   AZ=<path to az 2.90> ./04b-create-link-cli290.sh
set -euo pipefail
. "$(dirname "$0")/env.sh"
AZ=${AZ:-az}
DatabaseNames="[{database-name:LabDB01},{database-name:LabDB02},{database-name:LabDB03}]"
$AZ sql mi link create --resource-group "$RG" --instance-name "$MI_NAME" --name lab-sql-ag-dag \
  --partner-availability-group-name LAB-SQL-AG --instance-availability-group-name "${MI_AG:-sqlmi-milink-multidb-lab_AG}" \
  --databases "$DatabaseNames" --partner-endpoint "TCP://10.60.1.10:5022" \
  --instance-link-role Secondary --failover-mode Manual --seeding-mode Automatic --link-mode MultiDatabase "$@"
