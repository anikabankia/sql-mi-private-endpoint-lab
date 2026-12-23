# SQL MI link, multi-database mode: lab repro

Lab built 2026-12-08 to reproduce a customer report about a multi-database Managed Instance link.
Everything is still running. Nothing in this repo tears anything down.

## Questions and answers (summary)
The customer runs a multi-database MI link (SQL Server AG to SQL MI) and asked three things. Details and evidence are in Findings below.

| # | Customer question | Answer from the lab | Status |
|---|---|---|---|
| 1 | `ALTER AVAILABILITY GROUP ... MODIFY` failed with "Participant availability replica '...-dv-ag' not found in the distributed availability group '<garbled>'". Why, and why is the DAG name garbled? | The failure is the name. MI link names the MI-side AG `<MIName>_AG` (underscore), and the statement used `-ag` (hyphen). With `<MIName>_AG` it works. This naming is not documented, and the failover article's example points at the instance name. The garbled DAG name in Msg 19508 reproduces on **SQL Server 2022 CU28** in Invoke-Sqlcmd, sqlcmd.exe and T-SQL TRY/CATCH alike, so on SQL Server it comes from the engine, not PowerShell (finding 1). | Name: answered. Garbled text on SQL Server: reproduced. On SQL MI: **open**. The customer ran everything on SQL MI. On this lab's MI (secondary), the same statement returns Msg 35221, not 19508 (finding 5). The MI-as-primary case is not tested yet. |
| 2 | Any reason not to set the DAG replicas to synchronous commit before failing over? | No. For a planned failover, switch to synchronous commit first so the secondary is caught up. With the correct MI AG name, MODIFY succeeded, and both DAG replicas plus every internal per-database replica changed to SYNCHRONOUS_COMMIT (finding 2). | Answered. One difference: after the switch on SQL Server, the MI's catalog and `az sql mi link show` still report Async. |
| 3 | How do I check sync health of every database in the DAG? (The extra group_ids in `sys.dm_hadr_database_replica_states` don't match the DAG.) | In multi-DB mode each database has an internal per-database group, on both SQL Server and SQL MI, listed in `sys.dm_hadr_internal_availability_groups` with `distributed_availability_group_id` = the DAG group_id. The documented LSN and lag queries return 0 rows in this mode. Use `sql/41-multidb-link-health.sql`. Run it on the **primary** for `secondary_lag_seconds`; on the secondary it shows state and health only. Don't alert on the MI DAG-level state, which showed NOT_HEALTHY while every database was HEALTHY (findings 3 and 6). | Answered. |

SME input received during the investigation:
- MI-side AG is `<MIName>_AG`: confirmed.
- The per-database group_ids are hidden internal AGs: confirmed, and they exist on SQL Server as well as SQL MI.
- The garbled name is "probably PowerShell": not what the lab shows on SQL Server; the SQL MI path is still open.

Next test: fail the link over so SQL MI is primary, then rerun questions 1 to 3 on SQL MI.

## Azure context
- Set `SUBSCRIPTION_ID`, then `. scripts/env.sh`. Built in a Visual Studio Enterprise subscription.
- Resource group: `rg-milink-multidb-lab` (RG metadata in eastus2). Tag: `purpose=milink-multidb-repro`.
- Region: **centralus**. eastus2 refused SQL MI with "Provisioning is restricted in this region".
  The first eastus2 network (`vnet-milink-lab`, `nsg-sqlmi`, `nsg-sqlvm`, `rt-sqlmi`) is still there, unused (it costs nothing).
- Secrets: `secrets/passwords.env` (gitignored).

## What's running
| Resource | Details |
|---|---|
| VNet `vnet-milink-lab-cus` 10.60.0.0/16 | `snet-sqlmi` 10.60.0.0/24 (delegated, `nsg-sqlmi-cus`, `rt-sqlmi-cus`), `snet-sqlvm` 10.60.1.0/24 (`nsg-sqlvm-cus`). NSGs allow 5022, 11000-11999 and 1433 between the subnets |
| SQL MI `sqlmi-milink-multidb-lab` | GP Next-gen (GPv2), Gen5, 4 vCores, 64 GB, update policy SQLServer2022, public endpoint off. Created as **Freemium**, later switched to **Regular** (see finding 0) |
| VM `vm-sql2022-lab` (10.60.1.10) | D4s_v5, image `sql2022-ws2022:sqldev-gen2` 16.0.260610 (CU25). Patched to **SQL Server 2022 CU28, KB5125472, 16.0.4325.4**. Standard public IP for outbound only, no inbound internet rules |
| SQL Server AG `LAB-SQL-AG` | CLUSTER_TYPE=NONE, single node, databases LabDB01, LabDB02 and LabDB03, `sp_multidb_milink` = 1 |
| DAG / link `lab-sql-ag-dag` | LinkMode MultiDatabase, MI-side AG `sqlmi-milink-multidb-lab_AG`. State: SYNCHRONIZED/HEALTHY, now SYNCHRONOUS_COMMIT on SQL Server (repro b) |

## Scripts (run in order)
- `scripts/01-network.sh`, `02-create-mi.sh`, `03-create-vm.sh`
- `scripts/vm/01-install-cu28.ps1` (Download Center URL plus SHA256 check), then `02-bootstrap-sql.ps1` (sysadmin via single-user mode, HADR, -T1800 -T9567, firewall), then `05-install-sqlserver-module.ps1` (SqlServer 22.4.5.1)
- `sql/10-sqlserver-prepare.sql` (master key, certificate, endpoint, databases, backups, `sp_multidb_milink 1`, AG)
- `sql/20-get-sql-cert.sql`, then `az sql mi partner-cert create` and `endpoint-cert show`, then `sql/21-sqlserver-trust-and-dag.sql`
- `sql/22-recreate-dag-mi-ag-convention.sql`: DAG recreated with the MI AG name `<MIName>_AG`
- `scripts/05-mi-to-paid.sh`, then `scripts/04b-create-link-cli290.sh` (the doc command; it needs CLI 2.90, so it was run from a venv)
- Repro: `scripts/vm/30-repro-a-wrong-name.ps1`, `sql/31-repro-a-messages.sql`, `sql/32-repro-b-correct-name.sql`, `sql/40-dmv-capture.sql`, `sql/41-multidb-link-health.sql`
- Helpers: `scripts/vmrun.sh` (run-command), `scripts/runsql.sh` (sqlcmd on the VM, output copied to `results/`), `scripts/fetch.sh`

## Findings (only what was observed; inferences are marked)
0. **Link creation on the free offer failed.** Every multi-DB link PUT on the Freemium instance returned `500 InternalServerError`, with CLI 2.90 and with REST at api-versions 2025-08-01-preview and 2026-08-01-preview. A probe with a fake partner AG failed the same way, and the SQL Server errorlog showed no connection attempt. So the failure happens on the Azure side before the link reaches SQL Server. After `az sql mi update --pricing-model Regular --gpv2 true` (about 1 minute), the same command succeeded at once (`results/30-*`, `33-*`, `35-*`). *Inference:* multi-DB link creation is broken or unsupported on Freemium. The free-offer doc says only that stop/start isn't supported with multi-DB links.
1. **(a) The garbled DAG name is in the engine.** It isn't caused by Invoke-Sqlcmd. The error is Msg 19508 and the template is `... Participant availability replica '%.*ls' not found in the distributed availability group '%.*ls'.` The second argument always renders as `'鹐縍ɧ...'` (UTF-16 `9E50 7E0D 0267 002E 000E 002E 002E`). It looks the same in Invoke-Sqlcmd (SqlServer 22.4.5.1), sqlcmd.exe, and T-SQL `ERROR_MESSAGE()`. It happens before and after the link is synchronized, for a wrong MI AG name or a wrong SQL AG name, and the bytes are identical on every call. `FORMATMESSAGE(19508, ...)` fails with "error during formatting". The customer's typo is a user error. The garbled name in the message is a product defect (SQL Server 2022 CU28).
2. **(b) The correct name works.** MODIFY ... SYNCHRONOUS_COMMIT succeeds, both DAG replicas show SYNCHRONOUS_COMMIT, and the change carries through to the internal per-database replicas. On MI, though, `sys.availability_replicas` and `az sql mi link show` (`replicationMode`) still report Async.
3. **(c) The extra group_ids are internal per-database groups.** In multi-DB mode each database's link row in `sys.dm_hadr_database_replica_states` carries the group_id of an internal per-database group. These appear in `sys.dm_hadr_internal_availability_groups`, whose `distributed_availability_group_id` is the DAG's group_id. The customer's NOT IN query returns 3 rows on SQL Server (one per database). On MI it also returns master and msdb. The documented failover-how-to LSN and lag queries return **0 rows** in multi-DB mode. Use `sql/41-multidb-link-health.sql`. On MI, the DAG-level `dm_hadr_availability_group_states` showed NOT_HEALTHY while every database was healthy.
4. **MI-side AG naming.** The MI-side AG `sqlmi-milink-multidb-lab_AG` has the group_id of the instance's existing system AG: model/managed_model, group 421A6435..., which appeared in the MI errorlog before any link existed. SQL Server automatically appended `;Database=[managed_model]` to that DAG replica's endpoint_url. None of the four Learn pages I read mention a `<MIName>_AG` convention. The scripts article suggests `AG_<db_name>_MI`. Whether a name that doesn't follow the convention works on a paid instance was not tested.

## Verification pass (2026-12-08, later)
5. **The same MODIFY run on SQL MI does not give 19508.** Run on the MI (SQL auth, sysadmin), the hyphen-name ALTER fails with **Msg 35221** ("Always On Availability Groups replica manager is disabled on this instance"), not 19508 (`results/d-mi-wrong-name-on-mi.txt`, `sql/50-mi-wrong-name-on-mi.sql`). In this lab, 19508 with the garbled DAG name only came from the SQL Server side.
6. **Query 41 reads differently on each side.** On SQL Server it returns the MI replica rows (`is_local=0`, SECONDARY) with `secondary_lag_seconds`; use this side for lag. On MI it returns the MI's local per-DB groups (`is_local=1`, PRIMARY, lag NULL), so it shows state and health but not lag (`results/c-health-query-*.txt`, `results/e-health-now-sqlserver.txt`).
7. **Azure CLI 2.81 cannot see the multi-DB link.** `az sql mi link list` returns `[]` and `link show` returns ResourceNotFound. REST at 2025-08-01-preview shows it (MultiDatabase, replicationMode Async).
8. **The query the SME recommended returns 0 rows in multi-DB mode, on both sides.** It joins `sys.dm_hadr_database_replica_states.group_id` directly to the DAG's `group_id` (`sql/60-customer-query-dag-join.sql`). The second query in that file goes through `sys.dm_hadr_internal_availability_groups` and returns 3 rows on each side (`results/f-customer-query-*.txt`).
9. **The customer's own query works on the primary only.** It links through `sys.dm_hadr_internal_availability_replicas.distributed_availability_group_replica_id` (`sql/61-customer-fixed-query.sql`). On SQL Server, the primary, it returns 3 rows: PRIMARY, CONNECTED, HEALTHY, lag 0. On SQL MI as secondary it returns **0 rows**, because the secondary has no `is_local = 0` replica state rows to join to (`results/g-customer-fixed-*.txt`).
10. **Corrected versions of the failover article's two queries** are in `sql/62-corrected-article-queries.sql`, tested on both sides (`results/h-corrected-*.txt`). The LSN query returns the link row on SQL Server and the local row on SQL MI, with matching LSNs. The health query returns one row per database on the primary and none on the secondary.

## Private endpoint test (run 2026-12-22, results/pe-*.txt)
Customer question (22 Dec): does MI link work when SQL Server reaches the MI only through a private endpoint? The PE doc says PEs serve port 1433 only. The customer needs a unique destination address per MI for firewall allow rules.
Not run yet because the subscription was Disabled (spending limit). Once it's enabled again, start the MI and VM, then run `scripts/20-run-pe-test.sh`. Results go to `results/pe-*.txt`.
- T0 baseline: link health, plus the IPs on the 5022 endpoint on both sides (`sql/70-link-connections.sql`)
- T1 PE `pe-sqlmi-lab` in `snet-pe` 10.60.2.0/24
- T2 TCP 1433/5022 to the PE IP vs the VNet-local FQDN
- T3 PE-only network: NSG denies VM subnet <-> MI subnet (`scripts/11-pe-only-nsg.sh on`)
- T4 DAG's MI replica pointed at the PE IP (`sql/71-dag-to-pe.sql`)
- T5 restore (`sql/72-dag-restore-vnet-local.sql`, NSG off); the link never dropped, see README-private-endpoint-test.md
- Cleanup when told: `scripts/12-pe-cleanup.sh`

### Results (2026-12-22)
- T2: PE 10.60.2.4: 1433 open, **5022 closed**. VNet-local endpoint (10.60.0.9, the MI subnet's internal load balancer): 1433 and 5022 open.
- T0: the link doesn't run over the VNet-local IP. SQL Server -> MI connections land on the **MI node IP 10.60.0.13, port 11002** (redirect range 11000-11999). MI -> SQL Server 5022 comes **from 10.60.0.13**. So firewall rules see node IPs in the MI subnet, which can change. That's why the docs say to allow the whole subnet range.
- T3: NSG deny between the VM and MI subnets blocked new TCP connections, but the **established link flows stayed CONNECTED** (connect_time unchanged; NSGs don't cut existing flows). This doesn't prove the link breaks.
- T4/T5: `ALTER AVAILABILITY GROUP ... MODIFY AVAILABILITY GROUP ... LISTENER_URL` on SQL Server fails with **Msg 47523** ("Specified option is not supported for altering distributed availability group in which secondary participant is Azure SQL Managed Instance"). You can't repoint an existing link at a PE. Testing that would need a new link.
- MI stop is refused while the link exists: `ManagementServiceStopManagedInstancePartOfFailoverGroup`.
