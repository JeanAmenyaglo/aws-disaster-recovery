module "vpc" {
  source = "git::https://github.com/JeanAmenyaglo/terraform-infra-platform.git//modules/vpc?ref=v1.0.0"

  name               = "dr-primary"
  vpc_cidr           = "10.40.0.0/16"
  public_subnet_cidr = "10.40.1.0/24"
  availability_zone  = "ca-central-1a"
}

module "security_group" {
  source = "git::https://github.com/JeanAmenyaglo/terraform-infra-platform.git//modules/security-group?ref=v1.0.0"

  name   = "dr-primary"
  vpc_id = module.vpc.vpc_id
}

module "web" {
  source = "git::https://github.com/JeanAmenyaglo/terraform-infra-platform.git//modules/ec2-instance?ref=v1.0.0"

  name              = "dr-primary"
  subnet_id         = module.vpc.public_subnet_id
  security_group_id = module.security_group.security_group_id
}