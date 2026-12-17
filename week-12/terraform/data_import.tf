# Private S3 bucket for database import
resource "aws_s3_bucket" "data_import" {
  bucket_prefix = "propertylite-import-"
  force_destroy = false

  tags = {
    Name    = "propertylite-data-import"
    Project = "PropertyLite-Capstone"
  }
}

# Block all public access
resource "aws_s3_bucket_public_access_block" "data_import" {
  bucket = aws_s3_bucket.data_import.id

  block_public_acls       = true
  ignore_public_acls      = true
  block_public_policy     = true
  restrict_public_buckets = true
}

# Enable server-side encryption
resource "aws_s3_bucket_server_side_encryption_configuration" "data_import" {
  bucket = aws_s3_bucket.data_import.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

# IAM role for the ECS data import task
resource "aws_iam_role" "data_import" {
  name = "propertylite-capstone-import-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Principal = {
        Service = "ecs-tasks.amazonaws.com"
      }
      Action = "sts:AssumeRole"
    }]
  })
}

# Least-privilege permission for the SQL file
resource "aws_iam_role_policy" "data_import" {
  name = "propertylite-s3-import-policy"
  role = aws_iam_role.data_import.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = ["s3:GetObject"]
      Resource = "${aws_s3_bucket.data_import.arn}/properties_sanitized.sql"
    }]
  })
}

output "data_import_bucket_name" {
  value = aws_s3_bucket.data_import.id
}

output "data_import_role_arn" {
  value = aws_iam_role.data_import.arn
}