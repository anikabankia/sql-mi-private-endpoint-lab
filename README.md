# SQL Managed Instance link over a private endpoint: lab evidence

This repo holds a lab that tests one customer question: **can a Managed Instance link (SQL Server to Azure SQL MI) run over a private endpoint to the MI?** Everything here was built and run in a lab subscription between 8 and 22 Dec 2026. Every claim below points to a raw output file in `results/`.

## Bottom line
**No.** A new link created with SQL Server able to reach the MI only through its private endpoint failed with `CloudLifterChimeraUcsConnectionNoResponse` ("Azure SQL Managed Instance link creation failed because either connection to SQL Server failed or SQL Server did not respond"). The control run used the same database, AG, certificates and ARM call over the normal VNet path. It connected and was HEALTHY within 30 seconds.

Why: a link needs three network paths, and a private endpoint provides none of them.

| Path the link uses | Seen in the lab | Through the private endpoint? |
|---|---|---|
| SQL Server to the MI's VNet-local endpoint, TCP 5022 | 10.60.0.9:5022 (internal load balancer in the MI subnet) | No. 5022 is closed on the private endpoint |
| SQL Server to the **MI node**, HADR port 11000-11999 | 10.60.0.13:11002 | No. 11002 is closed on the private endpoint, and the node IP can change after a failover |
| **MI to SQL Server**, TCP 5022, from the node IP | 10.60.0.13 to 10.60.1.10:5022 | No. Private endpoints only carry connections into the MI |

This agrees with Learn. The connectivity architecture page says: "Private endpoints only carry client traffic and can't be used for data replication between two instances, such as failover groups or Managed Instance link."

## The customer's question
The customer's SQL Servers use firewall traffic enforcement, so each allow rule needs a dedicated, unique destination per MI. They can't target the virtual cluster's shared address, so they planned to give each MI a private endpoint and point the rule at it. The private endpoint documentation says only port 1433 is supported, and their link failed. They asked whether this is the cause, whether a fix is possible (extending the private endpoint to 5022), and what to do in the meantime.

## Questions for the product group
1. **Interim:** is a dedicated subnet per MI that needs a link the right answer for a unique firewall target? The allow rule would then target that subnet's range (at least 32 addresses), in both directions: SQL Server outbound 5022 and 11000-11999 to the range, and inbound 5022 from the range. Is there a better option?
2. **Feature request:** would the product group consider link support over private endpoints? The lab shows this needs more than opening 5022: the node HADR ports, and the MI's connections back to SQL Server.
3. **Side findings, for awareness:**
   - Changing the MI replica's `LISTENER_URL` on an existing link fails with Msg 47523.
   - The MI can't be stopped while a link exists (`ManagementServiceStopManagedInstancePartOfFailoverGroup`).

## Where to look
| File | What it is |
|---|---|
| `README-private-endpoint-test.md` | **Full write-up.** Setup, every step, results with file references, documentation quotes, limits of the test |
| `results/e2e-*` | End-to-end test: the link over the private endpoint (fails) and the control (works) |
| `results/e2e-activity-log-all.json` | The ARM failure with the error code and message |
| `results/e2e-e1-ports-pe-only.txt`, `results/e2e-c1-ports-direct.txt` | Port tests to the private endpoint, the VNet-local endpoint and the MI node, for ports 1433, 5022 and 11002 |
| `results/pe-t0-connections-*.txt` | Live link connections on both sides: which IPs and ports the link actually uses |
| `results/pe-t*` | First pass: port tests, NSG test, LISTENER_URL change attempt |
| `README-multidb-link-repro.md` | Earlier work in the same lab (8 Dec): multi-database link naming, error 19508, health queries |

## Lab
| Item | Value |
|---|---|
| SQL MI | General Purpose next-gen, 4 vCores, centralus, public endpoint off, subnet 10.60.0.0/24 |
| SQL Server | SQL Server 2022 CU28 on an Azure VM, 10.60.1.10, subnet 10.60.1.0/24 |
| Private endpoint | Group `managedInstance`, 10.60.2.4, subnet 10.60.2.0/24 (no NSG), same VNet |
| Private-endpoint-only simulation | NSG deny between the SQL Server and MI subnets in both directions, plus a hosts-file entry mapping the MI FQDN to the private endpoint. The hosts entry stands in for a private DNS zone |
| Link | Multi-database mode, created through ARM `Microsoft.Sql/managedInstances/distributedAvailabilityGroups`, api-version 2025-08-01-preview |

The subscription ID is masked as `<subscription-id>` in the shared copy.

## How the end-to-end test was run
1. Deleted the existing link (ARM delete, then `DROP AVAILABILITY GROUP` on SQL Server). This removed the established connections. NSG rule changes don't affect connections that already exist.
2. `scripts/11-pe-only-nsg.sh on`, then `scripts/vm/80-hosts.ps1` (FQDN to private endpoint), then the port test `scripts/vm/81-node-ports.ps1`.
3. `sql/e2e/81-new-ag-and-dag.sql` (LabDB04, AG `LAB-SQL-AG2`, DAG `pe-e2e-dag`), then `scripts/e2e-link.sh put pe-e2e-dag LAB-SQL-AG2 LabDB04`.
4. Polled `scripts/e2e-link.sh get` and captured SQL Server state (`sql/e2e/82-state.sql`) and the activity log.
5. Control: dropped the DAG, `11-pe-only-nsg.sh off`, removed the hosts entry, then the same steps 3-4 with DAG `ctl-e2e-dag`.

The first-pass scripts are `scripts/10-pe-create.sh`, `scripts/20-run-pe-test.sh` and `sql/70-72`. The lab build scripts are listed in `README-multidb-link-repro.md`. Secrets come from `secrets/passwords.env`, which isn't included.

## Limits
- The private endpoint was in the MI's own VNet. A private endpoint in another VNet or behind on-premises routing wasn't tested. The port and direction limits shouldn't depend on where it sits, but that wasn't checked.
- General Purpose only. On Business Critical, failovers move the primary between nodes, so node IP changes are more frequent.
- The dedicated-subnet option was not tested.
