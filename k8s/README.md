# Kustomize Structure for EFS Deployments

This directory contains Kustomize configurations for deploying EFS-backed applications across multiple environments.

## Directory Structure

```
k8s/
├── base/                          # Base manifests (shared across all environments)
│   ├── kustomization.yaml
│   ├── storageclass.yaml
│   ├── pvc.yaml
│   └── deployment.yaml
└── overlays/                      # Environment-specific overlays
    ├── dev/
    │   ├── kustomization.yaml
    │   ├── namespace.yaml
    │   ├── deployment-patch.yaml
    │   └── storageclass-patch.yaml
    ├── staging/
    │   ├── kustomization.yaml
    │   ├── namespace.yaml
    │   ├── deployment-patch.yaml
    │   └── storageclass-patch.yaml
    └── production/
        ├── kustomization.yaml
        ├── namespace.yaml
        ├── deployment-patch.yaml
        ├── storageclass-patch.yaml
        └── hpa.yaml
```

## Environment Differences

| Feature | Dev | Staging | Production |
|---------|-----|---------|------------|
| Replicas | 1 | 2 | 3 |
| CPU Request | 50m | 75m | 100m |
| Memory Request | 64Mi | 96Mi | 128Mi |
| HPA | No | No | Yes (3-10) |
| EFS Path | /dev | /staging | /production |
| Update Interval | 15s | 20s | 30s |
| Anti-affinity | No | No | Yes |

## Prerequisites

Before deploying, update the EFS ID in `k8s/base/storageclass.yaml`:

```bash
# Get EFS ID from Terraform
EFS_ID=$(terraform output -raw efs_id)

# Update storageclass
sed -i "s/PLACEHOLDER_EFS_ID/$EFS_ID/g" k8s/base/storageclass.yaml
```

## Local Testing

### Build and preview manifests

```bash
# Dev
kustomize build k8s/overlays/dev

# Staging
kustomize build k8s/overlays/staging

# Production
kustomize build k8s/overlays/production
```

### Validate manifests

```bash
# Validate dev
kustomize build k8s/overlays/dev | kubectl apply --dry-run=client -f -

# Validate staging
kustomize build k8s/overlays/staging | kubectl apply --dry-run=client -f -

# Validate production
kustomize build k8s/overlays/production | kubectl apply --dry-run=server -f -
```

### Deploy locally

```bash
# Deploy to dev
kustomize build k8s/overlays/dev | kubectl apply -f -

# Deploy to staging
kustomize build k8s/overlays/staging | kubectl apply -f -

# Deploy to production
kustomize build k8s/overlays/production | kubectl apply -f -
```

## GitLab CI/CD Pipeline

The `.gitlab-ci.yml` pipeline automates deployments:

### Pipeline Stages

1. **Validate** - Validates all Kustomize overlays
2. **Build** - Builds manifests and creates artifacts
3. **Deploy** - Deploys to environments (manual trigger)

### Branch Strategy

- `develop` branch → Dev environment
- `main` branch → Staging environment
- Git tags → Production environment

### Manual Deployment

All deployments require manual approval:

1. Push to appropriate branch
2. Go to GitLab CI/CD → Pipelines
3. Click "Play" button on deploy job
4. Monitor deployment logs

### Rollback

For production rollbacks:

1. Go to GitLab CI/CD → Pipelines
2. Find the pipeline with the tag
3. Click "Play" on `rollback:production` job

## GitLab Variables

Configure these in GitLab CI/CD Settings → Variables:

| Variable | Description | Example |
|----------|-------------|---------|
| `AWS_ACCESS_KEY_ID` | AWS access key | `AKIA...` |
| `AWS_SECRET_ACCESS_KEY` | AWS secret key | `secret` |
| `AWS_DEFAULT_REGION` | AWS region | `us-gov-west-1` |
| `CLUSTER_NAME` | EKS cluster name | `my-eks-cluster` |

Mark `AWS_SECRET_ACCESS_KEY` as **Protected** and **Masked**.

## Customization

### Add a new environment

1. Create new overlay directory:
```bash
mkdir -p k8s/overlays/qa
```

2. Create `kustomization.yaml`:
```yaml
apiVersion: kustomize.config.k8s.io/v1beta1
kind: Kustomization
namespace: qa
resources:
  - ../../base
  - namespace.yaml
patches:
  - path: deployment-patch.yaml
```

3. Add to `.gitlab-ci.yml`

### Modify base resources

Edit files in `k8s/base/` - changes apply to all environments.

### Environment-specific changes

Edit patch files in `k8s/overlays/<env>/` - changes apply only to that environment.

## Verification

After deployment:

```bash
# Check pods
kubectl get pods -n <environment>

# Check PVC
kubectl get pvc -n <environment>

# Check logs
kubectl logs -n <environment> -l app=efs-writer --tail=50

# Verify EFS mount
kubectl exec -n <environment> deployment/efs-writer -- df -h /shared

# Check file writes
kubectl exec -n <environment> deployment/efs-writer -- tail /shared/<env>-app.log
```

## Troubleshooting

### Kustomize build fails

```bash
# Validate YAML syntax
kustomize build k8s/overlays/dev 2>&1 | grep -i error

# Check for missing files
ls -la k8s/base/
ls -la k8s/overlays/dev/
```

### Deployment fails

```bash
# Check events
kubectl get events -n <environment> --sort-by='.lastTimestamp'

# Check pod status
kubectl describe pod -n <environment> -l app=efs-writer

# Check CSI driver
kubectl logs -n kube-system -l app=efs-csi-controller
```

### EFS mount issues

```bash
# Verify StorageClass
kubectl get sc efs-sc -o yaml

# Check PVC status
kubectl describe pvc -n <environment> efs-claim

# Verify EFS security group allows port 2049 from VPC CIDR
```

## Best Practices

1. **Always test in dev first** before promoting to staging/production
2. **Use semantic versioning** for production tags (v1.0.0, v1.1.0)
3. **Review generated manifests** before applying
4. **Monitor deployments** using `kubectl rollout status`
5. **Keep base minimal** - put environment-specific config in overlays
6. **Use ConfigMaps** for environment variables
7. **Enable HPA** in production for auto-scaling
8. **Set resource limits** to prevent resource exhaustion

## Additional Resources

- [Kustomize Documentation](https://kustomize.io/)
- [GitLab CI/CD for Kubernetes](https://docs.gitlab.com/ee/user/clusters/agent/)
- [EFS CSI Driver](https://github.com/kubernetes-sigs/aws-efs-csi-driver)
