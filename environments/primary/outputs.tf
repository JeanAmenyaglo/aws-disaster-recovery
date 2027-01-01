output "web_url" {
  description = "Open this in a browser to see the primary server's page"
  value       = "http://${module.web.public_ip}"
}

output "instance_id" {
  description = "ID of the primary server"
  value       = module.web.instance_id
}

output "data_bucket" {
  description = "Name of the primary S3 bucket"
  value       = aws_s3_bucket.data.id
}

output "records_table" {
  description = "Name of the primary DynamoDB table"
  value       = aws_dynamodb_table.records.name
}