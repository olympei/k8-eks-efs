terraform {
  required_version = ">= 1.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = var.aws_region
}

locals {
  common_tags = {
    Environment = var.environment
    ManagedBy   = "Terraform"
    Project     = var.cluster_name
  }
}

# VPC Module
module "vpc" {
  source = "./modules/vpc"

  name         = var.cluster_name
  vpc_cidr     = var.vpc_cidr
  az_count     = var.az_count
  cluster_name = var.cluster_name
  tags         = local.common_tags
}

# EKS Cluster Module
module "eks" {
  source = "./modules/eks"

  cluster_name            = var.cluster_name
  cluster_version         = var.cluster_version
  vpc_id                  = module.vpc.vpc_id
  private_subnet_ids      = module.vpc.private_subnet_ids
  public_subnet_ids       = module.vpc.public_subnet_ids
  endpoint_private_access = var.endpoint_private_access
  endpoint_public_access  = var.endpoint_public_access
  enable_encryption       = var.is_govcloud
  is_govcloud             = var.is_govcloud
  tags                    = local.common_tags
}

# EKS Node Group Module
module "eks_nodes" {
  source = "./modules/eks-nodes"

  cluster_name              = var.cluster_name
  vpc_id                    = module.vpc.vpc_id
  subnet_ids                = module.vpc.private_subnet_ids
  cluster_security_group_id = module.eks.cluster_security_group_id
  desired_size              = var.node_desired_size
  min_size                  = var.node_min_size
  max_size                  = var.node_max_size
  instance_types            = var.node_instance_types
  disk_size                 = var.node_disk_size
  is_govcloud               = var.is_govcloud
  tags                      = local.common_tags

  depends_on = [module.eks]
}

# EFS Module
module "efs" {
  source = "./modules/efs"

  name                = var.cluster_name
  vpc_id              = module.vpc.vpc_id
  vpc_cidr            = module.vpc.vpc_cidr
  subnet_ids          = module.vpc.private_subnet_ids
  encrypted           = true
  enable_encryption   = var.is_govcloud
  oidc_provider_arn   = module.eks.oidc_provider_arn
  oidc_provider_url   = module.eks.oidc_provider_url
  node_iam_role_name  = module.eks_nodes.node_iam_role_name
  tags                = local.common_tags

  depends_on = [module.eks]
}
