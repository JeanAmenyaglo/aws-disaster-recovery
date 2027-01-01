terraform {
  required_version = ">= 1.5"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }

  backend "s3" {
    bucket       = "jean-tfstate-platform-2410"
    key          = "disaster-recovery/primary/terraform.tfstate"
    region       = "ca-central-1"
    use_lockfile = true
  }
}

provider "aws" {
  region = "ca-central-1"

  default_tags {
    tags = {
      Project     = "aws-disaster-recovery"
      Environment = "primary"
      ManagedBy   = "terraform"
    }
  }
}