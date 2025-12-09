# Production-Ready EKS + EFS Deployment Guide

This configuration fixes all the mount errors you encountered and follows AWS best practices.

## What Was Fixed

### 1. **amazon-efs-utils Installation** ✅
- Added launch template with user data that installs `amazon-efs-utils` on all nodes
- Fixes: `Could not start amazon-efs-mount-watchdog` error
- Fixes: `mount.nfs4: access denied` error

### 2. **efs-utils.conf Configuration** ✅
- Pre-configures `/etc/amazon/efs/efs-utils.conf` with:
  - `fips_mode_enabled` (set based on GovCloud flag)
  - `retry_nfs_mount_command = true`
  - Mount watchdog settings
- Eliminates all config warnings

### 3. **IAM Roles for Service Accounts (IRSA)** ✅
- Created OIDC provider for the cluster
- Dedicated IAM role for EFS CSI driver using IRSA
- Production best practice: pods use temporary credentials, not node IAM role
- More secure and auditable

### 4. **Security Groups** ✅
- EFS security group allows NFS (port 2049) from entire VPC CIDR
- Works for EKS nodes and any other VPC resources

### 5. **Production Kubernetes Manifests** ✅
- Both static and dynamic provisioning examples
- TLS encryption enabled (`mountOptions: [tls, iam]`)
- Multi-pod deployment to test ReadWriteMany
- Resource limits on all pods

## Deployment Steps

### Step 1: Deploy Infrastructure

```bash
# Initialize Terraform
terraform init

# Review plan
terraform plan

# Deploy (takes ~15 minutes)
terraform apply

# Save outputs
terraform output -raw efs_id > efs_id.txt
terraform output -raw efs_access_point_id > efs_ap_id.txt
terraform output -raw efs_csi_driver_role_arn > efs_role_arn.txt
```

### Step 2: Configure kubectl

```bash
aws eks update-kubeconfig --region us-gov-west-1 --name my-eks-cluster

# Verify connection
kubectl get nodes
```

### Step 3: Update Helm Values

```bash
# Replace the placeholder in helm-values.yaml
EFS_ROLE_ARN=$(cat efs_role_arn.txt)
sed -i "s|\${EFS_CSI_DRIVER_ROLE_ARN}|$EFS_ROLE_ARN|g" helm-values.yaml
```

### Step 4: Install EFS CSI Driver

```bash
# Add Helm repo
helm repo add aws-efs-csi-driver https://kubernetes-sigs.github.io/aws-efs-csi-driver/
helm repo update

# Install driver
helm upgrade --install aws-efs-csi-driver aws-efs-csi-driver/aws-efs-csi-driver \
  --namespace kube-system \
  -f helm-values.yaml \
  --wait

# Verify installation
kubectl get pods -n kube-system -l app.kubernetes.io/name=aws-efs-csi-driver
```

Expected output:
```
NAME                                  READY   STATUS    RESTARTS   AGE
efs-csi-controller-xxxxx              3/3     Running   0          2m
efs-csi-controller-yyyyy              3/3     Running   0          2m
efs-csi-node-zzzzz                    3/3     Running   0          2m
efs-csi-node-aaaaa                    3/3     Running   0          2m
```

### Step 5: Update Kubernetes Manifests

```bash
# Replace placeholders
EFS_ID=$(cat efs_id.txt)
EFS_AP_ID=$(cat efs_ap_id.txt)

sed -i "s|\${EFS_ID}|$EFS_ID|g" kubernetes-manifests.yaml
sed -i "s|\${EFS_ACCESS_POINT_ID}|$EFS_AP_ID|g" kubernetes-manifests.yaml
```

### Step 6: Deploy Test Workloads

```bash
# Deploy all resources
kubectl apply -f kubernetes-manifests.yaml

# Watch pods come up
kubectl get pods -w
```

### Step 7: Verify Everything Works

```bash
# Check PVCs are bound
kubectl get pvc
# Should show: Bound status for both efs-claim-static and efs-claim-dynamic

# Check pods are running
kubectl get pods
# All pods should be Running

# Verify static mount is writing
kubectl logs efs-app-static --tail=10

# Verify dynamic mount is writing
kubectl logs efs-app-dynamic --tail=10

# Verify multi-pod shared access
kubectl logs -l app=efs-writer --tail=30
# Should see writes from multiple pods to the same file

# Exec into a pod and verify mount
kubectl exec -it efs-app-static -- sh
# Inside pod:
ls -la /data
cat /data/static-test.txt
df -h /data  # Should show EFS mount
exit
```

## Troubleshooting

### If pods are stuck in ContainerCreating

```bash
# Check events
kubectl describe pod efs-app-static

# Check CSI driver logs
kubectl logs -n kube-system -l app=efs-csi-controller --tail=50

# Check node driver logs
kubectl logs -n kube-system -l app=efs-csi-node --tail=50
```

### Verify Node Has EFS Utils

```bash
# Get node name
NODE=$(kubectl get nodes -o jsonpath='{.items[0].metadata.name}')

# SSH to node (if you have access) or use SSM
# Verify efs-utils is installed
rpm -qa | grep amazon-efs-utils

# Check efs-utils config
cat /etc/amazon/efs/efs-utils.conf
```

### Check Security Groups

```bash
# Get EFS mount target IPs
aws efs describe-mount-targets --file-system-id $(cat efs_id.txt) --region us-gov-west-1

# From a node, test connectivity
kubectl run -it --rm debug --image=busybox --restart=Never -- sh
# Inside pod:
nc -zv <mount-target-ip> 2049
```

### Check IAM Permissions

```bash
# Verify service account annotation
kubectl get sa efs-csi-controller-sa -n kube-system -o yaml

# Should see:
# annotations:
#   eks.amazonaws.com/role-arn: arn:aws-us-gov:iam::ACCOUNT:role/CLUSTER-efs-csi-driver
```

## Production Considerations

### High Availability
- EFS CSI controller runs 2 replicas with anti-affinity
- EFS mount targets in multiple AZs
- Node group can scale across AZs

### Security
- TLS encryption in transit (`mountOptions: [tls]`)
- IAM authentication (`mountOptions: [iam]`)
- KMS encryption at rest (GovCloud)
- IRSA for least privilege access
- IMDSv2 required on nodes

### Monitoring
```bash
# Watch CSI driver metrics
kubectl top pods -n kube-system -l app.kubernetes.io/name=aws-efs-csi-driver

# Check PVC events
kubectl get events --field-selector involvedObject.kind=PersistentVolumeClaim

# EFS CloudWatch metrics
aws cloudwatch get-metric-statistics \
  --namespace AWS/EFS \
  --metric-name ClientConnections \
  --dimensions Name=FileSystemId,Value=$(cat efs_id.txt) \
  --start-time $(date -u -d '1 hour ago' +%Y-%m-%dT%H:%M:%S) \
  --end-time $(date -u +%Y-%m-%dT%H:%M:%S) \
  --period 300 \
  --statistics Average \
  --region us-gov-west-1
```

### Backup
```bash
# Enable AWS Backup for EFS
aws backup create-backup-plan --backup-plan file://backup-plan.json --region us-gov-west-1
```

## Clean Up

```bash
# Delete Kubernetes resources
kubectl delete -f kubernetes-manifests.yaml

# Uninstall CSI driver
helm uninstall aws-efs-csi-driver -n kube-system

# Destroy infrastructure
terraform destroy
```

## Cost Optimization

- EFS Lifecycle Policy: Moves files to IA after 30 days (already configured)
- Use EFS Bursting mode for variable workloads
- Consider EFS One Zone for non-critical data (50% cheaper)
- Monitor with AWS Cost Explorer

## Support

If you still encounter mount errors:
1. Check the CSI driver logs first
2. Verify security groups allow port 2049
3. Ensure nodes have amazon-efs-utils installed
4. Verify IAM permissions for the CSI driver role
5. Check EFS mount targets are in the same VPC as nodes
