output "replica_bucket" {
  description = "Name of the replica bucket in Calgary"
  value       = aws_s3_bucket.replica.id
}

output "replica_bucket_arn" {
  description = "ARN of the replica bucket, needed by the primary's replication rule"
  value       = aws_s3_bucket.replica.arn
}

output "backup_vault_name" {
  description = "Name of the backup vault in Calgary"
  value       = aws_backup_vault.dr.name
}