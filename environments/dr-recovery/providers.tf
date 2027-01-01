terraform {
  required_version = ">= 1.5"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }

  backend "s3" {
    bucket       = "jean-tfstate-dr-2410"
    key          = "dr-recovery/terraform.tfstate"
    region       = "ca-west-1"
    use_lockfile = true
  }
}

provider "aws" {
  region = "ca-west-1"

  default_tags {
    tags = {
      Project     = "aws-disaster-recovery"
      Environment = "dr-recovery"
      ManagedBy   = "terraform"
    }
  }
}