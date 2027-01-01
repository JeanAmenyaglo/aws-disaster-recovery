# AWS Disaster Recovery: Montreal to Calgary

A small web service with a file bucket and a database table, protected against the loss of an entire AWS region. It is built with Terraform. I simulated the failure for real by destroying the primary region, recovered in a second region by following a written runbook, and timed it against targets.

![Architecture](docs/architecture.svg)

## Targets and results

| Measure | Target | Measured on game day |
|---------|--------|----------------------|
| RPO, files (data I can lose) | 1 hour | No files lost |
| RPO, database table | 1 hour | 45 min 21 s worst case. A record written after the last backup was lost, as expected |
| RTO (time to recover) | 30 minutes | 8 min 14 s until server and data were back; 14 min 50 s until verification finished |

These are single measurements on a tiny dataset, so treat them as proof that the design works, not as a benchmark. A larger table would take longer to back up, copy and restore.

The recovered site running in Calgary:

![Recovered site](docs/recovered-site.png)

## The problem

If the AWS region hosting a service is lost, everything in it goes with it, including backups stored in the same region. Recovery has to come from somewhere else, and it has to be tested, because an untested recovery plan is a guess.

## Strategy and why

| Strategy | Cost while idle | Recovery time |
|----------|-----------------|---------------|
| Backup and restore | Very low | Slowest |
| Pilot light | Low | Faster |
| Warm standby | Medium | Fast |
| Active-active | Highest | Near zero |

I chose **backup and restore, with the data replicated continuously**. A 1-hour RPO and 30-minute RTO do not justify paying for idle servers. What cannot be rebuilt from code is the data, so the data is the part kept alive in the second region. The servers are rebuilt from Terraform only when needed.

## How it works

- **Primary (Montreal, ca-central-1):** a web server, an S3 bucket and a DynamoDB table, built from reusable Terraform modules pinned to release `v1.0.0` of my [terraform-infra-platform](https://github.com/JeanAmenyaglo/terraform-infra-platform) project.
- **Files:** S3 cross-region replication copies new objects to Calgary within seconds (24 seconds in my test). Delete markers are deliberately not replicated, so an accidental delete in Montreal does not erase the copy.
- **Database:** an hourly AWS Backup plan backs up the table and copies each backup to a vault in Calgary (about 2.5 minutes in my test).
- **Standby (Calgary, ca-west-1):** only the cheap, always-on parts: the replica bucket, the backup vault and a restore role.
- **Recovery (Calgary):** the servers are defined in Terraform but not built until a disaster. Its state is stored in Calgary, and it uses a different network range (10.50.0.0/16), so recovery does not depend on Montreal.

## The game day

1. Wrote a record and a file in Montreal, and waited for the backup and copy to reach Calgary.
2. Wrote a second record and file **after** the last backup, to measure what a real disaster would lose.
3. Simulated the disaster with `terraform destroy` on the whole primary environment (23 resources).
4. Followed [the runbook](docs/runbook.md) step by step: rebuilt the servers in Calgary with Terraform and restored the table from the copied backup.
5. Verified: the first record came back, the second did not (written after the last backup), both files survived, and the web server answered.

## Problems found and fixed

| Problem | When found | Fix |
|---------|------------|-----|
| The only backup role was part of the Montreal Terraform, so destroying Montreal would have deleted the role needed to restore | On paper, before the game day | Created a restore role in the always-on Calgary environment |
| Restoring a copied recovery point failed with "missing encryption type" | During the game day | Added `"encryptionType":"Default"` to the restore request and updated the runbook |

## What I learned

- A disaster recovery plan must not depend on the region that fails: the restore role, the Terraform state and the backups all live in Calgary.
- S3 replication only copies objects created after the rule exists, and both buckets need versioning.
- Files and database rows recover differently: replication takes seconds, scheduled backups leave a gap. RPO is that gap.
- A game day finds problems that a design review misses, and it turns estimates into measurements.

## Known limitations

- No domain or DNS failover. Users would need the new server address. A real deployment would use Route 53 health checks and failover records.
- The Terraform modules come from GitHub, so recovery needs GitHub to be reachable. Mirroring the modules would remove that dependency.
- The restored table has a new name; an application would need to be pointed at it.
- S3 Replication Time Control (a 15-minute guarantee) is not enabled, to save cost.
- Failing back to Montreal after the region recovers is out of scope.
- The environment is destroyed after each test session, so it is not running now.

## Repository layout

```
environments/
  primary/       Montreal: web server, bucket, table, backup plan
  dr-standby/    Calgary, always on: replica bucket, backup vault, restore role
  dr-recovery/   Calgary, built only during a disaster: network and web server
docs/
  runbook.md     step-by-step recovery procedure and game day results
  architecture.svg
  recovered-site.png
```

## Running it yourself

S3 bucket names are globally unique, so change the bucket names to your own. Create a state bucket in each region first. Then apply `dr-standby` first (the primary's replication and backup copy need it to exist), then `primary`. `dr-recovery` is applied only during recovery. The full recovery steps are in [the runbook](docs/runbook.md).