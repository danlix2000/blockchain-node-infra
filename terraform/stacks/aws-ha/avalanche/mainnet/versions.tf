# =============================================================================
# Terraform Configuration - HA Multi-Region Avalanche
# =============================================================================
# Remote State: Copy cloud.tf.example to cloud.tf and configure your
# HCP Terraform (Terraform Cloud) organization and workspace.
# See: https://developer.hashicorp.com/terraform/cli/cloud/settings
# =============================================================================

terraform {
  required_version = ">= 1.10"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
    ansible = {
      source  = "ansible/ansible"
      version = "~> 1.3.0"
    }
    local = {
      source  = "hashicorp/local"
      version = "~> 2.5"
    }
  }
}

# -----------------------------------------------------------------------------
# Provider Aliases - Multi-Region
# -----------------------------------------------------------------------------
# Each region gets its own provider alias. The ha-region-avax module receives
# the appropriate provider via the `providers` argument.
# To add a new region: add a provider alias here + module block in main.tf.

provider "aws" {
  region = "us-east-1"

  default_tags {
    tags = {
      Project     = var.project_name
      Environment = "prod"
      ManagedBy   = "terraform"
    }
  }
}

provider "aws" {
  alias  = "eu_west_1"
  region = "eu-west-1"

  default_tags {
    tags = {
      Project     = var.project_name
      Environment = "prod"
      ManagedBy   = "terraform"
    }
  }
}
