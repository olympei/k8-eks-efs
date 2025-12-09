# EKS with EFS - Working Configuration

This Terraform configuration creates a fully functional EKS cluster with EFS storage, fixing the "access denied" mount issue.

## What's Included

- VPC with public/private subnets across 2 AZs
- EKS cluster (v1.28) with managed node group
- EFS file system with mount targets in each AZ
- **Critical security group rules allowing NFS traffic (port 2049) from nodes to EFS**
- EFS access point with proper POSIX permissions
- IAM roles and policies for EFS CSI driver

## Prerequisites

- AWS CLI configured
- kubectl installed
- Terraform >= 1.0

## Deploy

```bash
# Initialize and apply
terraform init
terraform apply

# Configure kubectl
aws eks update-kubeconfig --region us-east-1 --name my-eks-cluster

# Install EFS CSI Driver
kubectl apply -k "github.com/kubernetes-sigs/aws-efs-csi-driver/deploy/kubernetes/overlays/stable/?ref=release-1.7"

# Get EFS ID from terraform output
terraform output efs_id

# Update kubernetes-manifests.yaml with your EFS ID
# Replace ${EFS_ID} with the actual ID

# Deploy test resources
kubectl apply -f kubernetes-manifests.yaml

# Verify
kubectl get pvc
kubectl get pods
kubectl logs efs-app
```

## Key Fix for Your Issue

The critical part that fixes your "access denied" error is in the EFS security group:

```hcl
ingress {
  from_port       = 2049
  to_port         = 2049
  protocol        = "tcp"
  security_groups = [aws_security_group.node.id]
}
```

This allows NFS traffic from your EKS nodes to the EFS mount targets.

## Clean Up

```bash
kubectl delete -f kubernetes-manifests.yaml
terraform destroy
```
# k8-eks-efs
