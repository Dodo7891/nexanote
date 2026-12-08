# Infrastructure de NexaNotes sur AWS (corrigée pour AWS-0104, AWS-0107 et AWS-0132)

terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = "eu-west-3"
}

resource "aws_kms_key" "exports" {
  description             = "Clé KMS pour le chiffrement du bucket d'exports NexaNotes"
  deletion_window_in_days = 10
  enable_key_rotation     = true
}

# Bucket des exports de notes
resource "aws_s3_bucket" "exports" {
  bucket = "nexanotes-exports-demo"
}

resource "aws_s3_bucket_server_side_encryption_configuration" "exports" {
  bucket = aws_s3_bucket.exports.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.exports.arn
    }
  }
}

resource "aws_s3_bucket_acl" "exports" {
  bucket     = aws_s3_bucket.exports.id
  acl        = "private"
  depends_on = [aws_s3_bucket_public_access_block.exports]
}

# Groupe de sécurité de la machine d'administration
resource "aws_security_group" "admin" {
  name        = "nexanotes-admin"
  description = "Acces administration"

  ingress {
    description = "SSH"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["10.0.0.0/8"]
  }

  egress {
    description = "Sortie HTTPS restreinte"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["10.0.0.0/8"]
  }
}

resource "aws_s3_bucket_public_access_block" "exports" {
  bucket = aws_s3_bucket.exports.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}