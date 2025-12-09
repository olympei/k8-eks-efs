terraform {
  required_version = ">= 1.0"
}

# EFS Security Group
resource "aws_security_group" "efs" {
  name        = "${var.name}-efs-sg"
  description = "Security group for EFS mount targets"
  vpc_id      = var.vpc_id

  # Allow NFS traffic from VPC CIDR
  ingress {
    from_port   = 2049
    to_port     = 2049
    protocol    = "tcp"
    cidr_blocks = [var.vpc_cidr]
    description = "Allow NFS from VPC CIDR"
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = merge(
    var.tags,
    {
      Name = "${var.name}-efs-sg"
    }
  )
}

# KMS Key for EFS encryption
resource "aws_kms_key" "efs" {
  count                   = var.enable_encryption ? 1 : 0
  description             = "EFS Encryption Key"
  deletion_window_in_days = 7
  enable_key_rotation     = true

  tags = merge(
    var.tags,
    {
      Name = "${var.name}-efs-key"
    }
  )
}

resource "aws_kms_alias" "efs" {
  count         = var.enable_encryption ? 1 : 0
  name          = "alias/${var.name}-efs"
  target_key_id = aws_kms_key.efs[0].key_id
}

# EFS File System
resource "aws_efs_file_system" "main" {
  creation_token = var.name
  encrypted      = var.encrypted
  kms_key_id     = var.enable_encryption ? aws_kms_key.efs[0].arn : null

  lifecycle_policy {
    transition_to_ia = var.transition_to_ia
  }

  tags = merge(
    var.tags,
    {
      Name = "${var.name}-efs"
    }
  )
}

# EFS Mount Targets
resource "aws_efs_mount_target" "main" {
  count           = length(var.subnet_ids)
  file_system_id  = aws_efs_file_system.main.id
  subnet_id       = var.subnet_ids[count.index]
  security_groups = [aws_security_group.efs.id]
}

# EFS Access Point
resource "aws_efs_access_point" "main" {
  file_system_id = aws_efs_file_system.main.id

  posix_user {
    gid = var.posix_gid
    uid = var.posix_uid
  }

  root_directory {
    path = var.root_directory_path
    creation_info {
      owner_gid   = var.posix_gid
      owner_uid   = var.posix_uid
      permissions = var.root_directory_permissions
    }
  }

  tags = merge(
    var.tags,
    {
      Name = "${var.name}-access-point"
    }
  )
}

# IAM Role for EFS CSI Driver (using IRSA)
resource "aws_iam_role" "efs_csi_driver" {
  name = "${var.name}-efs-csi-driver"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Principal = {
        Federated = var.oidc_provider_arn
      }
      Action = "sts:AssumeRoleWithWebIdentity"
      Condition = {
        StringEquals = {
          "${replace(var.oidc_provider_url, "https://", "")}:sub" = "system:serviceaccount:kube-system:efs-csi-controller-sa"
          "${replace(var.oidc_provider_url, "https://", "")}:aud" = "sts.amazonaws.com"
        }
      }
    }]
  })

  tags = var.tags
}

# IAM Policy for EFS CSI Driver
resource "aws_iam_policy" "efs_csi_driver" {
  name        = "${var.name}-efs-csi-driver"
  description = "Policy for EFS CSI driver"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "elasticfilesystem:DescribeAccessPoints",
          "elasticfilesystem:DescribeFileSystems",
          "elasticfilesystem:DescribeMountTargets",
          "elasticfilesystem:CreateAccessPoint",
          "elasticfilesystem:DeleteAccessPoint",
          "elasticfilesystem:TagResource",
          "ec2:DescribeAvailabilityZones"
        ]
        Resource = "*"
      },
      {
        Effect = "Allow"
        Action = [
          "elasticfilesystem:CreateAccessPoint"
        ]
        Resource = "*"
        Condition = {
          StringLike = {
            "aws:RequestTag/efs.csi.aws.com/cluster" = "true"
          }
        }
      },
      {
        Effect = "Allow"
        Action = [
          "elasticfilesystem:DeleteAccessPoint"
        ]
        Resource = "*"
        Condition = {
          StringEquals = {
            "aws:ResourceTag/efs.csi.aws.com/cluster" = "true"
          }
        }
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "efs_csi_driver" {
  policy_arn = aws_iam_policy.efs_csi_driver.arn
  role       = aws_iam_role.efs_csi_driver.name
}

# Also attach to node role for backward compatibility
resource "aws_iam_role_policy_attachment" "efs_csi_driver_node" {
  count      = var.node_iam_role_name != "" ? 1 : 0
  policy_arn = aws_iam_policy.efs_csi_driver.arn
  role       = var.node_iam_role_name
}
