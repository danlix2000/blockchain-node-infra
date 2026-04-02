# =============================================================================
# Terraform Configuration
# =============================================================================
# Remote State: Copy cloud.tf.example to cloud.tf and configure your
# HCP Terraform (Terraform Cloud) organization and workspace.
# See: https://developer.hashicorp.com/terraform/cli/cloud/settings
# =============================================================================

terraform {
  required_version = ">= 1.10"

  required_providers {
    latitudesh = {
      source  = "latitudesh/latitudesh"
      version = "~> 2.5.0"
    }
    ansible = {
      source  = "ansible/ansible"
      version = "~> 1.3.0"
    }
    local = {
      source  = "hashicorp/local"
      version = "~> 2.5"
    }
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

# Auth via LATITUDESH_AUTH_TOKEN environment variable
provider "latitudesh" {}

# Route 53 DNS only - no other AWS resources in bare metal stacks.
# Set AWS_ACCESS_KEY_ID + AWS_SECRET_ACCESS_KEY env vars when route53_zone_id is set.
provider "aws" {
  region                      = "us-east-1" # Route 53 is a global service
  skip_credentials_validation = true
  skip_requesting_account_id  = true
}
