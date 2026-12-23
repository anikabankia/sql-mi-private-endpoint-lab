#!/usr/bin/env bash
# Runs the whole private-endpoint test (T1-T5) and saves output in results/pe-*.txt. Leaves the PE in place; see 12-pe-cleanup.sh.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"; . "$here/env.sh"; R="$here/../results"
FQDN=$(az sql mi show -g $RG -n $MI_NAME --query fullyQualifiedDomainName -o tsv)
SQLS="-S . -E"; MIC="$MI_CONN"
echo "== T0 baseline (link health + link connections) =="
"$here/runsql.sh" "$here/../sql/41-multidb-link-health.sql" pe-t0-health-sqlserver
"$here/runsql.sh" "$here/../sql/70-link-connections.sql" pe-t0-connections-sqlserver
"$here/runsql.sh" "$here/../sql/70-link-connections.sql" pe-t0-connections-mi "$MIC"
echo "== T1 create private endpoint =="
"$here/10-pe-create.sh" | tee "$R/pe-t1-create.txt"
PEIP=$(head -1 "$R/pe-t1-create.txt")
echo "== T2 port test: PE vs VNet-local =="
"$here/vmrun.sh" "$here/vm/10-pe-port-test.ps1" "PeIp=$PEIP" "Fqdn=$FQDN" | tee "$R/pe-t2-ports.txt"
echo "== T3 PE-only network: deny VM<->MI subnet =="
"$here/11-pe-only-nsg.sh" on; sleep 90
"$here/vmrun.sh" "$here/vm/10-pe-port-test.ps1" "PeIp=$PEIP" "Fqdn=$FQDN" | tee "$R/pe-t3-ports-pe-only.txt"
"$here/runsql.sh" "$here/../sql/70-link-connections.sql" pe-t3-connections-sqlserver
echo "== T4 point the DAG at the PE =="
"$here/runsql.sh" "$here/../sql/71-dag-to-pe.sql" pe-t4-dag-to-pe "$SQLS" -- "PEIP=$PEIP"; sleep 120
"$here/runsql.sh" "$here/../sql/70-link-connections.sql" pe-t4-connections-sqlserver
"$here/runsql.sh" "$here/../sql/41-multidb-link-health.sql" pe-t4-health-sqlserver
echo "== T5 restore: VNet-local URL, NSG open =="
"$here/runsql.sh" "$here/../sql/72-dag-restore-vnet-local.sql" pe-t5-dag-restore
"$here/11-pe-only-nsg.sh" off; sleep 120
"$here/runsql.sh" "$here/../sql/41-multidb-link-health.sql" pe-t5-health-sqlserver
"$here/runsql.sh" "$here/../sql/70-link-connections.sql" pe-t5-connections-sqlserver
echo done
