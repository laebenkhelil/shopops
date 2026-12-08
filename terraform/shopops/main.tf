
# terraform/main.tf
# Socle AWS adapté au Learner Lab
# LabRole + sans NAT Gateway

terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }

  backend "s3" {
    bucket       = "shopops-tfstate-753-shopops-2026"
    key          = "shopops/terraform.tfstate"
    region       = "us-east-1"
    use_lockfile = true
  }
}

provider "aws" {
  region = "us-east-1"

  default_tags {
    tags = {
      Owner   = "ines"
      Project = "ShopOps"
    }
  }
}

data "aws_iam_role" "lab_role" {
  name = "LabRole"
}
data "aws_iam_role" "eks_cluster_role" {
  name = "c241432a6052644l18904661t1w753148-LabEksClusterRole-2PYAtVCf7MdS"
}

data "aws_iam_role" "eks_node_role" {
  name = "c241432a6052644l18904661t1w753148296-LabEksNodeRole-k97rkOKl0Q0D"
}

resource "aws_ecr_repository" "ui" {
  name                 = "retail-ui"
  image_tag_mutability = "MUTABLE"
  force_delete         = true

  image_scanning_configuration {
    scan_on_push = true
  }

  encryption_configuration {
    encryption_type = "AES256"
  }
}

resource "aws_dynamodb_table" "carts" {
  name         = "shopops-carts"
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "id"

  attribute {
    name = "id"
    type = "S"
  }

  attribute {
    name = "customerId"
    type = "S"
  }

  global_secondary_index {
    name            = "idx_global_customerId"
    hash_key        = "customerId"
    projection_type = "ALL"
  }
}

resource "aws_dynamodb_table" "incidents" {
  name         = "shopops-incidents"
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "id"

  attribute {
    name = "id"
    type = "S"
  }
}

resource "aws_eks_cluster" "shopops" {
  name     = "eks-shopops"
  role_arn = data.aws_iam_role.eks_cluster_role.arn
  version  = "1.36"
  access_config {
    authentication_mode = "API_AND_CONFIG_MAP"
  }

  vpc_config {
    subnet_ids              = aws_subnet.public[*].id
    endpoint_private_access = false
    endpoint_public_access  = true
  }
}
resource "aws_eks_access_entry" "jenkins" {
  cluster_name  = aws_eks_cluster.shopops.name
  principal_arn = data.aws_iam_role.lab_role.arn
  type          = "STANDARD"
}

resource "aws_eks_access_policy_association" "jenkins" {
  cluster_name  = aws_eks_cluster.shopops.name
  principal_arn = data.aws_iam_role.lab_role.arn

  policy_arn = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSEditPolicy"

  access_scope {
    type       = "namespace"
    namespaces = ["retail"]
  }

  depends_on = [
    aws_eks_access_entry.jenkins
  ]
}
resource "aws_eks_node_group" "workers" {
  cluster_name    = aws_eks_cluster.shopops.name
  node_group_name = "shopops-workers"
  node_role_arn   = data.aws_iam_role.eks_node_role.arn
  subnet_ids      = aws_subnet.public[*].id
  instance_types  = ["t3.medium"]

  scaling_config {
    desired_size = 2
    max_size     = 3
    min_size     = 1
  }

  depends_on = [
    aws_eks_cluster.shopops
  ]
}
