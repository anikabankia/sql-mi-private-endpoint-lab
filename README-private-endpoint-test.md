# Can a Managed Instance link run over a private endpoint? Lab test, 22 Dec 2026

**Result: no.** A new link created with SQL Server able to reach the MI only through its private endpoint failed (`CloudLifterChimeraUcsConnectionNoResponse`). The same link over the normal VNet path, with the same databases, certificates and commands, connected and was HEALTHY within 30 seconds. See "End-to-end test" below.

## The question
The customer's question: SQL Server A sits behind firewall traffic enforcement, so each allow rule needs a dedicated, unique destination address. If SQL MI B has a private endpoint, can the Managed Instance link (SQL Server A to SQL MI B) use that private endpoint? The Learn page "Azure Private Link and Private Endpoints - Azure SQL Managed Instance" says private endpoints only carry port 1433, and the link's default mirroring endpoint is 5022. The support engineer confirmed this from the documentation. The customer asked for it to be tested.

## Short answer
1. **Documented as unsupported.** The connectivity architecture page on Learn says: "Private endpoints only carry client traffic and can't be used for data replication between two instances, such as failover groups or Managed Instance link." The private endpoint overview says to use the VNet-local endpoint for "scenarios requiring connectivity on ports other than 1433, such as failover groups, distributed transactions, and Managed Instance link." A link through a private endpoint isn't a supported design, whatever ports are opened.
2. **The test agrees with the documented 1433-only limit.** The private endpoint answered on 1433 and didn't answer on 5022. The MI's VNet-local endpoint answered on both.
3. **Opening 5022 on the private endpoint wouldn't be enough.** The live link doesn't run over a single address and port. SQL Server's replication connections go to an **MI node IP on its HADR port in the 11000-11999 range** (11002 in this lab). The MI also **opens its own connections back** to SQL Server on 5022 from that node IP. A private endpoint only accepts connections going in to the MI. The link preparation article says the node and port "can change after any failover". That's why the link documentation asks for firewall rules on the whole MI subnet range in both directions.
4. **What this means for the reported failure:** if SQL Server can reach the MI only through the private endpoint, the link will fail, and opening 5022 won't fix it. To confirm on the customer's side, run the connectivity tests from the link preparation article in both directions:
   - "Test Port 5022" on the MI FQDN.
   - "Test HADR Port" on the node and HadrPort from `sys.dm_hadr_fabric_config_parameters`.
   - The test from SQL MI to SQL Server on 5022.

   Also check the SQL Server errorlog for link connection errors.
5. **Interim option for firewall enforcement:** give each MI that needs a link to an enforced server its own subnet. The subnet range is then unique to that MI and can be the target of the allow rule. This option follows from the documentation and from what the lab showed. It is not product group guidance, and I haven't tested a dedicated subnet setup. Caveats:
   - The rule targets an address range, not a single IP. An MI subnet needs at least 32 addresses (connectivity architecture, network requirements). Check that the enforcement product accepts a range.
   - Rules are needed in both directions: SQL Server outbound 5022 and 11000-11999 to the range, and inbound 5022 from the range.
   - Each MI subnet needs its own delegation, NSG and route table.
   - Moving an existing MI to a new subnet is a long-running management operation that ends with a short failover.
   - An FQDN-based allow rule doesn't solve it. The replication traffic goes to node IPs, not to the address the FQDN resolves to.

## Lab setup
| Item | Value |
|---|---|
| SQL MI | `sqlmi-milink-multidb-lab`, General Purpose next-gen, 4 vCores, centralus, public endpoint off |
| MI subnet | `snet-sqlmi` 10.60.0.0/24 (delegated) |
| SQL Server | `vm-sql2022-lab` 10.60.1.10, SQL Server 2022 CU28, subnet `snet-sqlvm` 10.60.1.0/24 |
| Link | `lab-sql-ag-dag`, multi-database mode, SYNCHRONIZED / HEALTHY at the start of the test |
| Private endpoint | `pe-sqlmi-lab`, group `managedInstance`, 10.60.2.4 in new subnet `snet-pe` 10.60.2.0/24, same VNet, connection Approved. No NSG on `snet-pe` |

Differences from a typical customer setup: the private endpoint is in the MI's own VNet, and no private DNS zone was set up. SQL Server reached the private endpoint by IP, so T2 is a TCP-only test. Customers usually place private endpoints in another VNet or on-premises path. That doesn't change the port or direction limits. The MI is General Purpose. On Business Critical, failovers move the primary between nodes, so node IPs change more often.

## What was run
Everything is in `scripts/20-run-pe-test.sh`, and the raw output is in `results/pe-*.txt`.

| Step | What | Result file |
|---|---|---|
| T0 | Baseline: link health, and the connections on the mirroring endpoint on both sides | `pe-t0-*` |
| T1 | Create the private endpoint | `pe-t1-create.txt` |
| T2 | TCP test from SQL Server to the private endpoint IP and the VNet-local FQDN, ports 1433 and 5022 | `pe-t2-ports.txt` |
| T3 | NSG deny between the SQL Server subnet and the MI subnet (both directions), leaving only the private endpoint path; repeat the TCP test | `pe-t3-*` |
| T4 | Try to point the link's MI replica at the private endpoint IP | `pe-t4-*` |
| T5 | Restore: remove the NSG deny rules and recheck the link | `pe-t5-*` |

## Results
### T2: ports (`results/pe-t2-ports.txt`)
| Target | Address | 1433 | 5022 |
|---|---|---|---|
| Private endpoint | 10.60.2.4 | True | **False** |
| VNet-local endpoint `sqlmi-milink-multidb-lab.bc3880553191.database.windows.net` | 10.60.0.9 (in the MI subnet) | True | True |

### T0: where the link traffic actually goes (`results/pe-t0-connections-*.txt`)
- On **SQL MI**, the DBM endpoint connections come from SQL Server 10.60.1.10 to **10.60.0.13:11002**. The MI's own replica URL in the DAG is `tcp://10.60.0.13:11002`.
- On **SQL Server**, the mirroring endpoint (5022) has a connection coming in **from 10.60.0.13**, the MI node.
- SQL Server's DAG metadata lists the MI replica URL as beginning `tcp://sqlmi-milink-multidb-lab.bc3880553191.database.windows.net:5022`, which resolves to 10.60.0.9. The established connections, though, are to node 10.60.0.13 on HADR port 11002.
- This matches the link preparation article. Its connectivity test checks two things from SQL Server: 5022 on the instance FQDN, and the MI node on its HadrPort (example value 11002). It notes that these parameters "can change after any failover". *Not captured:* how SQL Server learns the node address after first contact. This is the HADR port, not the TDS "redirect" connection type.
- The T2 test covered 1433 and 5022 only. Ports 11000-11999 weren't tested against the private endpoint.

### T3: private-endpoint-only network (`results/pe-t3-*`)
With the NSG deny rules in place, new TCP connections from SQL Server to the VNet-local endpoint failed on both ports. The private endpoint still accepted 1433 but not 5022.

**The existing link stayed CONNECTED** (`pe-t3-connections-sqlserver.txt`) **and HEALTHY** (`pe-t4-health-sqlserver.txt`, captured with the deny rules still in place). LabDB03's `last_hardened_time` moved forward to 01:47:43 during the deny, so log kept flowing over the existing connections. On SQL Server, the MI's inbound connection kept its `connect_time` (01:31:50.647). The SQL Server-to-MI connections on 11002 weren't rechecked from the MI side.

This matches Learn's NSG overview: "New or updated rules in a network security group apply exclusively to new connections, leaving existing connections unaffected by the changes." So this step doesn't show the link failing. Any reconnect would need new connections, and the deny rules would block those.

### T4: point the link at the private endpoint (`results/pe-t4-dag-to-pe.txt`)
`ALTER AVAILABILITY GROUP [lab-sql-ag-dag] MODIFY AVAILABILITY GROUP ON 'sqlmi-milink-multidb-lab_AG' WITH (LISTENER_URL = 'tcp://10.60.2.4:5022;...')` failed:

> Msg 47523: 'ALTER AVAILABILITY GROUP MODIFY AVAILABILITY GROUP' command failed. Specified option is not supported for altering distributed availability group in which secondary participant is Azure SQL Managed Instance.

SQL Server rejects changing the MI replica's LISTENER_URL on an existing link. An end-to-end test over the private endpoint therefore needs a new link (see below).

### T5: restore (`results/pe-t5-*`)
NSG deny rules removed; the link was SYNCHRONIZED / HEALTHY, CONNECTED. The `connect_time` was unchanged (01:31:50.647), so the link never dropped, and this step doesn't show a recovery. The restore ALTER also returned Msg 47523, but the URL had never changed, so nothing needed restoring.

## End-to-end test: a new link over the private endpoint (E-steps, `results/e2e-*`)
The old link was deleted first (MI side through ARM, then `DROP AVAILABILITY GROUP` on SQL Server), so no established connections were left for the NSG to ignore.

| Step | What | Result |
|---|---|---|
| E1 | NSG deny between the SQL Server subnet and the MI subnet (both directions). A hosts-file entry on SQL Server maps the MI FQDN to the private endpoint 10.60.2.4, which is what a private DNS zone would do. | Private endpoint: 1433 open, **5022 and 11002 closed**. MI node 10.60.0.13: all ports closed (`e2e-e1-ports-pe-only.txt`) |
| E2 | New database LabDB04, AG `LAB-SQL-AG2`, DAG `pe-e2e-dag` whose MI replica URL uses the MI FQDN (so it goes to the private endpoint) | Created (`e2e-e2-sqlserver-setup.txt`) |
| E3 | Create the link (ARM PUT, `linkMode` MultiDatabase, partner endpoint `TCP://10.60.1.10:5022`) at 02:13:40 UTC | **Failed at 02:20:09 UTC** and rolled back. Activity log (`e2e-activity-log-all.json`): `ResourceOperationFailure` / `CloudLifterChimeraUcsConnectionNoResponse`: "Azure SQL Managed Instance link creation failed because either connection to SQL Server failed or SQL Server did not respond. Please verify the network connectivity and firewall rules ..." On SQL Server, the MI replica was DISCONNECTED / NOT_HEALTHY with no connections on 5022 (`e2e-e3-sqlserver-state.txt`) |
| C1 | **Control:** NSG deny removed, hosts entry removed (the FQDN resolves to the VNet-local endpoint 10.60.0.9 again) | VNet-local 10.60.0.9: 1433 and 5022 open. Node 10.60.0.13: 1433 and **11002** open. Private endpoint unchanged (`e2e-c1-ports-direct.txt`) |
| C2-C3 | Same database, same AG, new DAG `ctl-e2e-dag`, same ARM PUT at 02:27:05 UTC | **LinkSynchronizing / CONNECTED / HEALTHY by 02:27:39 UTC**. SQL Server shows a 5022 connection coming in from MI node 10.60.0.13 (`e2e-c3-*`, `e2e-c4-sqlserver-state.txt`) |
| Cleanup | Control link deleted, DAG dropped, MI stopped, VM deallocated | The private endpoint and AG `LAB-SQL-AG2` are left in place |

The control run also shows the port layout: the VNet-local endpoint (internal load balancer 10.60.0.9) answers on 5022 but not 11002, and the node (10.60.0.13) answers on 11002 but not 5022. A link needs both, plus the MI's own connection back to SQL Server. A single private endpoint address can't provide that.

## Documentation that agrees
- Private endpoint overview, Limitations: "Private endpoints to SQL Managed Instance can only be used to connect to port 1433 ... More complex connectivity scenarios requiring communication on other ports must be established via the instance's VNet-local endpoint." The same page says private endpoints allow connections "in one direction: from the private endpoint to Azure SQL Managed Instance."
- Connectivity architecture: "Private endpoints only carry client traffic and can't be used for data replication between two instances, such as failover groups or Managed Instance link."
- Private endpoint overview, about the VNet-local endpoint: "You can also use this endpoint to involve your instance in scenarios requiring connectivity on ports other than 1433, such as failover groups, distributed transactions, and Managed Instance link." The same page says: "Private endpoints always use the proxy connection type regardless of the connection type setting."
- Link preparation, connectivity test: "Since these parameters can change after any failover, be sure to generate them again, if necessary." Here "these parameters" are the node and HadrPort.
- NSG overview: "New or updated rules in a network security group apply exclusively to new connections, leaving existing connections unaffected by the changes."
- Managed Instance link preparation: "Bidirectional network connectivity between SQL Server and SQL Managed Instance is necessary for the link to work." It also says to open 5022 in both directions "to the entire subnet IP range" of the MI, and outbound 11000-11999 from SQL Server to the MI subnet.

## Not covered
- Private endpoint in a different VNet or behind on-premises routing (the lab used the same VNet).
- TCP 11000-11999 against the private endpoint.
- A dedicated-subnet setup with a firewall allow rule.
- Whether the product group would consider extending private endpoints to the link ports. Given the two-way traffic and the node IPs, that would take more than adding 5022.

## Other observation
While the link exists, the MI can't be stopped: `ManagementServiceStopManagedInstancePartOfFailoverGroup` (observed with `az sql mi stop`; output not saved).

## Cleanup
`scripts/12-pe-cleanup.sh` removes the private endpoint, its subnet and any leftover NSG test rules.
