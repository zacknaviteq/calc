terraform {
  required_version = ">= 1.10.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }

  backend "s3" {
    bucket       = "calc-tfstate-960410382237"
    key          = "calc/infra/k3s/terraform.tfstate"
    region       = "us-east-1"
    encrypt      = true
    use_lockfile = true
  }
}

provider "aws" {
  region              = var.region
  allowed_account_ids = [var.account_id]

  default_tags {
    tags = {
      Project   = "calc"
      Component = "k3s"
      ManagedBy = "terraform"
      Repo      = "zacknaviteq/calc"
    }
  }
}
