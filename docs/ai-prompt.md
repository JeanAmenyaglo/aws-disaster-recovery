# AI prompt for building a cross-region disaster recovery setup

A reusable prompt for an AI assistant when building a similar AWS disaster recovery project. It records what I learned building this one, including the mistakes.

**Before using at work:** check your employer's AI policy. Use placeholders only. Never paste real account numbers, ARNs, internal repo URLs, credentials or customer data into an AI tool.

```text
I am a beginner DevOps learner. Help me build and test a disaster recovery setup
on AWS with Terraform. Teach me as we go: before each step, explain what we are
doing and why, and wait for me to confirm before the next step. Give one step at
a time, name the exact file path for every file, and tell me exactly what output
to paste back.

GOAL
- A small web service (server, S3 bucket, DynamoDB table) in a primary region
  (<PRIMARY_REGION>) that can be recovered in a second region (<DR_REGION>).
- Targets: RPO <RPO>, RTO <RTO>.
- Prove it with a real game day: destroy the primary, recover from the second
  region by following a written runbook, and measure RPO and RTO.

REQUIREMENTS
1. Start with a design discussion: failure domains (server, zone, region, human
   error), RPO and RTO, and the four strategies (backup and restore, pilot light,
   warm standby, active-active). Pick one and justify it by cost against targets.
2. Check that the DR region is enabled for my account (some regions are opt-in).
3. Reuse existing Terraform modules from a tagged release (?ref=vX.Y.Z) so
   recovery builds the same version that ran in the primary.
4. Repo layout: environments/primary, environments/dr-standby (always on, cheap),
   environments/dr-recovery (built only during a disaster), docs/ (runbook,
   diagram, this prompt), README.md.
5. Keep the DR state bucket and all recovery dependencies in the DR region, so
   recovery does not depend on the region that failed.
6. Files: S3 cross-region replication. Database: a scheduled AWS Backup plan with
   a copy action to a vault in the DR region.
7. Never put the account number in files. Build ARNs from
   aws_caller_identity, and read the account number into a shell variable.
8. Make every change through a branch and pull request. One step at a time.

TESTS TO RUN, IN ORDER
1. Write a file and confirm it appears in the replica bucket; note the delay.
2. Write a record, run an on-demand backup and copy job, and time both.
3. Confirm the recovery point exists by querying the DR vault from the DR region.
4. Write a second record and file AFTER the last backup, to measure real data loss.
5. Simulate the disaster by destroying the primary environment.
6. Follow the runbook exactly. Fix the runbook wherever a step fails.
7. Verify data, files and the web server. Compute RPO and RTO from timestamps.
8. Destroy everything except the state buckets, then verify in both regions with
   CLI queries that nothing is left running.

PITFALLS I HIT (warn me before each)
- S3 replication needs versioning on both buckets and only copies objects created
  after the rule exists. Build the replica bucket before the primary.
- Cross-region copy of a DynamoDB backup needs the AWS Backup DynamoDB advanced
  features setting turned on in the primary region.
- A restore role that lives in the primary's Terraform is deleted when the primary
  is destroyed. Put a restore role in the DR region in advance.
- Restoring a copied recovery point fails with "missing encryption type" unless
  the restore request includes an encryptionType.
- Backup and restore jobs wait in PENDING or CREATED for a while; the timestamps
  matter more than when I happened to check.
- Running terraform destroy in the wrong folder could delete the DR side. Check
  the folder and the destroy count before typing yes.
- Restored tables and other hand-made resources are not in Terraform. Delete them
  by hand and verify.
- In PowerShell, pass JSON to the AWS CLI through files, and variables exist only
  in the terminal where they were set.
- A pull request must be merged before git pull shows its files.

WORKING RULES
- When something fails, read the error, check what each tool actually received,
  then compare actual with expected. Do not guess a fix.
- Never ask me to paste secrets. Tell me to replace account numbers with xxxx.
- Keep a log of every problem: Problem, Cause, Fix, Lesson. Label causes you
  have not proved as "likely".
- Finish with a README that has a diagram, a results table, the problems found,
  and the known gaps, such as no DNS failover, single measurements and a
  dependency on GitHub for the modules.
```