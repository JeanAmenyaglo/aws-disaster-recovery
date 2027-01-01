output "web_url" {
  value = "http://${module.web.public_ip}"
}

output "instance_id" {
  value = module.web.instance_id
}