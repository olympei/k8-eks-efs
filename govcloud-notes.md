# GovCloud Deployment Notes

## Key Differences for us-gov-west-1

### 1. IAM Policy ARNs
- Commercial: `arn:aws:iam::aws:policy/...`
- GovCloud: `arn:aws-us-gov:iam::aws:policy/...`
- **Handled automatically** via `is_govcloud` variable

### 2. KMS Encryption
- Added explicit KMS keys for EKS secrets and EFS
- Key rotation enabled for compliance
- Required for many GovCloud workloads

### 3. EKS Version Availability
Check available versions before deploying:
```bash
aws eks describe-addon-versions --region us-gov-west-1 --query 'addons[].addonVersions[].compatibilities[].clusterVersion' --output text | sort -u
```

Update `version` in main.tf if 1.28 isn't available.

### 4. EFS CSI Driver Installation
The GitHub method may not work. Use Helm instead:

```bash
# Add the repo
helm repo add aws-efs-csi-driver https://kubernetes-sigs.github.io/aws-efs-csi-driver/
helm repo update

# Install with GovCloud-compatible images
helm upgrade --install aws-efs-csi-driver aws-efs-csi-driver/aws-efs-csi-driver \
  --namespace kube-system \
  --set image.repository=public.ecr.aws/eks/aws-efs-csi-driver \
  --set controller.serviceAccount.create=true
```

### 5. Container Image Registry
- Use GovCloud ECR or approved registries
- Public ECR may have different endpoints
- Consider mirroring images to your own ECR

### 6. FIPS Compliance (Optional)
If FIPS mode is required, add to node user data:
```bash
# Enable FIPS mode on nodes
sudo fips-mode-setup --enable
```

### 7. Compliance Requirements
- CloudTrail logging (add if needed)
- VPC Flow Logs (add if needed)
- Config rules for continuous compliance
- All encryption at rest enabled ✓

### 8. Network Considerations
- Ensure your VPC CIDR doesn't conflict with other GovCloud networks
- NAT Gateway costs are higher in GovCloud
- Consider VPC endpoints for AWS services to reduce NAT traffic

## Deployment Steps

```bash
# Set GovCloud credentials
export AWS_PROFILE=govcloud

# Verify region
aws sts get-caller-identity --region us-gov-west-1

# Deploy
terraform init
terraform plan
terraform apply

# Configure kubectl
aws eks update-kubeconfig --region us-gov-west-1 --name my-eks-cluster

# Install EFS CSI driver (use Helm method above)

# Deploy workloads
kubectl apply -f kubernetes-manifests.yaml
```

## Cost Optimization
- GovCloud is ~10% more expensive than commercial
- Use Savings Plans or Reserved Instances
- Consider Spot instances for non-critical workloads
- Enable EFS lifecycle policies (already configured)
