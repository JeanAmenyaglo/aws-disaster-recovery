# Disaster Recovery Runbook

Scenario: the primary region (ca-central-1, Montreal) is lost. Recover service in ca-west-1 (Calgary).

Targets: **RPO 1 hour**, **RTO 30 minutes**.

What survives in Calgary without any action:

| Item | Where | How it got there |
|------|-------|------------------|
| Files | S3 bucket `jean-dr-replica-data-2410` | Cross-region replication (seconds to minutes) |
| Table data | Recovery points in vault `dr-standby-vault` | Hourly AWS Backup plan with cross-region copy |
| Restore role | IAM role `dr-standby-restore` | Created in advance, so recovery does not depend on Montreal |
| Terraform state | S3 bucket `jean-tfstate-dr-2410` | Stored in Calgary on purpose |

Prerequisites: AWS CLI configured, Terraform installed, network access to GitHub (the Terraform modules are pulled from a tagged release).

---

## 1. Declare the disaster and start the clock

Write down the current time. This is the start of the RTO measurement.

## 2. Confirm the DR assets exist

```powershell
aws s3 ls s3://jean-dr-replica-data-2410/ --region ca-west-1
aws backup list-recovery-points-by-backup-vault --backup-vault-name dr-standby-vault --region ca-west-1 --query "RecoveryPoints[].{Status:Status,Created:CreationDate}"
```

Expected: files listed, and at least one recovery point with status `COMPLETED`. The newest `Created` time tells you the real RPO (data written after it is lost).

## 3. Rebuild the servers in Calgary

```powershell
cd environments\dr-recovery
terraform init
terraform apply
```

Type `yes` after checking the plan (9 resources to add). Note the `web_url` output.

## 4. Restore the table from the newest backup

```powershell
$acct = aws sts get-caller-identity --query Account --output text
$rp = aws backup list-recovery-points-by-backup-vault --backup-vault-name dr-standby-vault --region ca-west-1 --query "sort_by(RecoveryPoints,&CreationDate)[-1].RecoveryPointArn" --output text
'{"targetTableName":"dr-recovery-records","encryptionType":"Default"}' | Out-File -Encoding ascii $env:TEMP\restore.json
$restoreId = aws backup start-restore-job --recovery-point-arn $rp --iam-role-arn "arn:aws:iam::${acct}:role/dr-standby-restore" --metadata file://$env:TEMP\restore.json --resource-type DynamoDB --region ca-west-1 --query RestoreJobId --output text
$restoreId
```

Check progress (repeat until `COMPLETED`):

```powershell
aws backup describe-restore-job --restore-job-id $restoreId --region ca-west-1 --query "{State:Status,Done:CompletionDate}"
```

## 5. Verify

Table data:

```powershell
'{"id":{"S":"record-001"}}' | Out-File -Encoding ascii $env:TEMP\key.json
aws dynamodb get-item --table-name dr-recovery-records --key file://$env:TEMP\key.json --region ca-west-1
```

Files:

```powershell
aws s3 ls s3://jean-dr-replica-data-2410/ --region ca-west-1
```

Web server: open the `web_url` from step 3 in a browser. It should show "Hello from dr-recovery".

## 6. Stop the clock

Write down the time when verification passes. RTO = this time minus the time from step 1.

---

## Known limitations

- There is no domain or DNS failover. Users would need the new server address (a real deployment would use Route 53 health checks and failover records).
- The Terraform modules come from GitHub. If GitHub were unreachable, step 3 would fail; a mirror of the modules would remove that dependency.
- The restored table is a new table (`dr-recovery-records`); the application would need to be pointed at it.
- Replication Time Control (a 15-minute replication guarantee) is not enabled, to save cost.
- Failing back to Montreal after the region recovers is out of scope.

## Game day results (1 January 2027)

The disaster was simulated by running `terraform destroy` on the primary environment (23 resources). It was declared at 07:46:25. Recovery followed this runbook in Calgary.

| Measure | Target | Measured |
|---------|--------|----------|
| RPO, files | 1 hour | No files lost. A file written at 07:39:12 was present in Calgary after recovery. Earlier single-sample replication test: 24 seconds |
| RPO, table | 1 hour | 45 min 21 s worst case. Newest recovery point was 07:01:04; the disaster was declared at 07:46:25. A record written at 07:39:12 was lost, as expected |
| RTO | 30 minutes | 8 min 14 s until server and data were restored (restore finished 07:54:39). 14 min 50 s until verification finished (08:01:15), including one failed restore attempt |

Supporting timings (single samples): manual backup 8 min, cross-region copy of that backup 2 min 24 s, rebuilding the servers with Terraform about 4 min.

These are single measurements on a tiny dataset. A larger table would take longer to back up, copy and restore.

### Problems found

| Problem | When found | Fix |
|---------|------------|-----|
| The only backup role lived in the Montreal Terraform, so destroying Montreal would have deleted the role needed to restore | On paper, before the game day | Added a restore role, `dr-standby-restore`, to the always-on Calgary environment |
| Restoring a copied recovery point failed with "missing encryption type" | During the game day | Added `"encryptionType":"Default"` to the restore metadata (step 4 above) |