mock_provider "aws" {}

variables {
  availability_zone = "us-east-1a"
  admin_cidrs       = ["203.0.113.10/32"]
  minecraft_cidrs   = ["203.0.113.10/32"]
  ami_id            = "ami-0123456789abcdef0"
  key_name          = "test-key"
  bucket_name       = "review-validation-test-bucket"
}

run "valid_network" {
  command = plan
}

run "subnet_outside_vpc" {
  command = plan
  module { source = "./modules/network" }
  variables {
    name        = "test"
    vpc_cidr    = "10.42.0.0/16"
    subnet_cidr = "10.43.1.0/24"
  }
  expect_failures = [aws_subnet.public]
}

run "subnet_wider_than_vpc" {
  command = plan
  module { source = "./modules/network" }
  variables {
    name        = "test"
    vpc_cidr    = "10.42.0.0/16"
    subnet_cidr = "10.42.0.0/15"
  }
  expect_failures = [aws_subnet.public]
}

run "minecraft_public_internet" {
  command = plan
  variables { minecraft_cidrs = ["0.0.0.0/0"] }
  expect_failures = [var.minecraft_cidrs]
}

run "minecraft_invalid_cidr" {
  command = plan
  variables { minecraft_cidrs = ["invalid"] }
  expect_failures = [var.minecraft_cidrs]
}
