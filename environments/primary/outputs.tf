output "web_url" {
  description = "Open this in a browser to see the primary server's page"
  value       = "http://${module.web.public_ip}"
}

output "instance_id" {
  description = "ID of the primary server"
  value       = module.web.instance_id
}