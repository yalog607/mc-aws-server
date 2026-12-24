terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    archive = {
      source  = "hashicorp/archive"
      version = "~> 2.4"
    }
  }
}

provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Project   = var.project_tag
      Owner     = var.owner_tag
      ManagedBy = "Terraform"
    }
  }
}

# AWS Academy Learner Lab: sử dụng lại LabRole có sẵn, TUYỆT ĐỐI không tạo IAM Role mới
data "aws_iam_role" "lab_role" {
  name = var.lab_role_name
}

data "aws_caller_identity" "current" {}
