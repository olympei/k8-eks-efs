# Terraform Infrastructure - Modular Structure

This directory contains Terraform modules for deploying EKS with EFS on AWS GovCloud.

## Module Structure

```
terraform/
├── main.tf                    # Root module - orchestrates all modules
├── variables.tf               # Root variables
├── outputs.tf                 # Root outputs
├── .gitlab-ci.yml            # CI/CD pipeline
├── environments/              # Environment-specific configurations
│   ├── dev.tfvars
│   ├── staging.tfvars
│   └── production.tfvars
└── modules/
    ├── vpc/                   # VPC, subnets, NAT, IGW
    │   ├── main.tf
    │   ├── variables.tf
    │   └── outputs.tf
    ├── eks/                   # EKS cluster, OIDC provider
    │   ├── main.tf
    │   ├── variables.tf
    │   └── outputs.tf
    ├── eks-nodes/             # Node groups, launch templates
    │   ├── main.tf
    │   ├── variables.tf
    │   ├── outputs.tf
    │   └── user-data.sh
    └── efs/                   # EFS, access points, CSI driver IAM
        ├── main.tf
        ├── variables.tf
        └── outputs.tf
```

## Modules

### VPC Module (`modules/vpc`)
Creates networking infrastructure:
- VPC with DNS support
- Public and private subnets across multiple AZs
- Internet Gateway
- NAT Gateway
- Route tables

**Inputs:**
- `name` - Name prefix
- `vpc_cidr` - VPC CIDR block (default: 10.0.0.0/16)
- `az_count` - Number of AZs (default: 2)
- `cluster_name` - For Kubernetes tags

**Outputs:**
- `vpc_id`, `vpc_cidr`
- `private_subnet_ids`, `public_subnet_ids`

### EKS Module (`modules/eks`)
Creates EKS cluster:
- EKS cluster with specified version
- Cluster IAM role and policies
- Security groups
- OIDC provider for IRSA
- Optional KMS encryption (GovCloud)

**Inputs:**
- `cluster_name`, `cluster_version`
- `vpc_id`, `private_subnet_ids`, `public_subnet_ids`
- `enable_encryption` - KMS encryption
- `is_govcloud` - ARN format adjustment

**Outputs:**
- `cluster_id`, `cluster_name`, `cluster_endpoint`
- `oidc_provider_arn`, `oidc_provider_url`

### EKS Nodes Module (`modules/eks-nodes`)
Creates node groups:
- Managed node group
- Launch template with EFS utils pre-installed
- Node IAM role and policies
- Security groups
- Auto-scaling configuration

**Inputs:**
- `cluster_name`, `vpc_id`, `subnet_ids`
- `desired_size`, `min_size`, `max_size`
- `instance_types`, `disk_size`

**Outputs:**
- `node_group_id`, `node_iam_role_arn`
- `node_security_group_id`

### EFS Module (`modules/efs`)
Creates EFS storage:
- EFS file system with encryption
- Mount targets in each AZ
- Access point with POSIX permissions
- Security group (allows NFS from VPC)
- IAM role for EFS CSI driver (IRSA)
- IAM policies

**Inputs:**
- `name`, `vpc_id`, `vpc_cidr`, `subnet_ids`
- `oidc_provider_arn`, `oidc_provider_url`
- `enable_encryption` - KMS encryption

**Outputs:**
- `efs_id`, `efs_access_point_id`
- `efs_csi_driver_role_arn`

## Usage

### Local Development

```bash
cd terraform

# Initialize
terraform init

# Plan for dev
terraform plan -var-file=environments/dev.tfvars

# Apply
terraform apply -var-file=environments/dev.tfvars

# Get outputs
terraform output
terraform output -raw efs_id
```

### Using Specific Modules

You can use individual modules in your own configurations:

```hcl
module "vpc" {
  source = "./modules/vpc"
  
  name         = "my-cluster"
  vpc_cidr     = "10.0.0.0/16"
  az_count     = 3
  cluster_name = "my-cluster"
}

module "eks" {
  source = "./modules/eks"
  
  cluster_name       = "my-cluster"
  vpc_id             = module.vpc.vpc_id
  private_subnet_ids = module.vpc.private_subnet_ids
  public_subnet_ids  = module.vpc.public_subnet_ids
}
```

### Environment Configuration

Each environment has its own tfvars file:

**dev.tfvars** - Development
- 1 node, t3.medium
- Minimal resources

**staging.tfvars** - Staging
- 2 nodes, t3.medium
- Production-like setup

**production.tfvars** - Production
- 3+ nodes, t3.large
- Larger disk, more capacity

## Module Benefits

1. **Reusability** - Use modules across multiple environments
2. **Maintainability** - Changes in one place affect all uses
3. **Testing** - Test modules independently
4. **Composition** - Mix and match modules as needed
5. **Versioning** - Tag module versions for stability

## Customization

### Add a New Module

```bash
mkdir -p modules/my-module
cd modules/my-module

# Create files
touch main.tf variables.tf outputs.tf
```

### Override Module Defaults

In your environment tfvars:

```hcl
# Override VPC CIDR
vpc_cidr = "172.16.0.0/16"

# Override node types
node_instance_types = ["t3.large", "t3.xlarge"]
```

### Add Module Variables

1. Add to module's `variables.tf`
2. Pass from root `main.tf`
3. Optionally add to root `variables.tf`

## CI/CD Integration

The `.gitlab-ci.yml` pipeline:
1. Validates all modules
2. Plans changes per environment
3. Applies with manual approval
4. Exports outputs to trigger K8s deployment

## Best Practices

1. **Version Modules** - Use Git tags for module versions
2. **Document Changes** - Update module READMEs
3. **Test Locally** - Run `terraform plan` before committing
4. **Use Variables** - Don't hardcode values
5. **Tag Resources** - Use consistent tagging strategy
6. **State Management** - Use remote state (S3 + DynamoDB)

## Troubleshooting

### Module Not Found

```bash
# Re-initialize to download modules
terraform init -upgrade
```

### Module Changes Not Applied

```bash
# Force module refresh
terraform get -update
terraform init -upgrade
```

### Circular Dependencies

Check module dependencies in root `main.tf`. Use `depends_on` if needed.

### State Issues

```bash
# List resources
terraform state list

# Show specific resource
terraform state show module.vpc.aws_vpc.main
```

## Migration from Flat Structure

If migrating from the old flat structure:

```bash
# 1. Backup state
terraform state pull > backup.tfstate

# 2. Move resources to modules
terraform state mv aws_vpc.main module.vpc.aws_vpc.main
terraform state mv aws_eks_cluster.main module.eks.aws_eks_cluster.main
# ... repeat for all resources

# 3. Verify
terraform plan  # Should show no changes
```

## Additional Resources

- [Terraform Modules Documentation](https://www.terraform.io/docs/language/modules/)
- [AWS EKS Best Practices](https://aws.github.io/aws-eks-best-practices/)
- [EFS CSI Driver](https://github.com/kubernetes-sigs/aws-efs-csi-driver)
