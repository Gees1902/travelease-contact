terraform {
  required_version = ">= 1.10, < 2.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

provider "aws" {
  region  = "us-east-1"
  profile = "gloria"

  default_tags {
    tags = {
      Project     = "TravelEase"
      Environment = "Lab"
      ManagedBy   = "Terraform"
    }
  }
}
resource "aws_dynamodb_table" "inquiries" {
  name         = "travelease-inquiries"
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "inquiryId"

  attribute {
    name = "inquiryId"
    type = "S"
  }

  server_side_encryption {
    enabled = true
  }

  point_in_time_recovery {
    enabled = true
  }
}