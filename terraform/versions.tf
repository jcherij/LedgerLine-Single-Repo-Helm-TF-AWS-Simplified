terraform {
  required_version = ">= 1.10.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.60"
    }
  }

  # Bucket, key and region are supplied at init: terraform init -backend-config=environments/production.backend.hcl
  backend "s3" {
    encrypt      = true
    use_lockfile = true
  }
}

provider "aws" {
  region = var.region

  # Tagging standard (STD-4) and tier classification (Tier 2)
  default_tags {
    tags = {
      app              = "ledgerline"
      env              = var.environment
      owner            = "payments-engineering"
      data-sensitivity = "client-financial"
      tier             = "2"
    }
  }
}
