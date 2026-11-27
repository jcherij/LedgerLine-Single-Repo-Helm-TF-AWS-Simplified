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

locals {
  # Meridian Capital tagging standard (STD-4) and tier classification (Tier 2)
  tags = {
    app              = "ledgerline"
    env              = var.environment
    owner            = "payments-engineering"
    data-sensitivity = "client-financial"
    tier             = "2"
  }
}

provider "aws" {
  region = var.region

  default_tags {
    tags = local.tags
  }
}

# Disaster-recovery copy of customer statements
provider "aws" {
  alias  = "dr"
  region = var.dr_region

  default_tags {
    tags = local.tags
  }
}
