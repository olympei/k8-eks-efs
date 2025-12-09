# Multi-Project GitLab Setup

This guide explains how to set up separate GitLab projects for Terraform infrastructure and Kubernetes deployments.

## Project Structure

```
├── terraform-infrastructure/          # GitLab Project 1
│   ├── .gitlab-ci.yml
│   ├── main.tf
│   ├── variables.tf
│   ├── outputs.tf
│   └── environments/
│       ├── dev.tfvars
│       ├── staging.tfvars
│       └── production.tfvars
│
└── kubernetes-deployments/            # GitLab Project 2
    ├── .gitlab-ci.yml
    ├── k8s/
    │   ├── base/
    │   └── overlays/
    │       ├── dev/
    │       ├── staging/
    │       └── production/
    └── helm-values.yaml.template
```

## Setup Steps

### 1. Create GitLab Projects

```bash
# Create Terraform project
curl --request POST --header "PRIVATE-TOKEN: <your_token>" \
  "https://gitlab.com/api/v4/projects" \
  --form "name=terraform-infrastructure" \
  --form "visibility=private"

# Create Kubernetes project
curl --request POST --header "PRIVATE-TOKEN: <your_token>" \
  "https://gitlab.com/api/v4/projects" \
  --form "name=kubernetes-deployments" \
  --form "visibility=private"
```

### 2. Configure Terraform Project

#### Create Pipeline Trigger Token

1. Go to Kubernetes project → Settings → CI/CD → Pipeline triggers
2. Create a new trigger token
3. Save the token (you'll need it for Terraform project)

#### Set GitLab Variables in Terraform Project

Go to Settings → CI/CD → Variables and add:

| Variable | Value | Protected | Masked |
|----------|-------|-----------|--------|
| `AWS_ACCESS_KEY_ID` | Your AWS access key | ✓ | ✗ |
| `AWS_SECRET_ACCESS_KEY` | Your AWS secret key | ✓ | ✓ |
| `TF_STATE_BUCKET` | S3 bucket for state | ✗ | ✗ |
| `K8S_PIPELINE_TRIGGER_TOKEN` | Token from K8s project | ✓ | ✓ |
| `K8S_PROJECT_URL` | `https://gitlab.com/api/v4/projects/<K8S_PROJECT_ID>` | ✗ | ✗ |

#### Create Environment Files

Create `environments/dev.tfvars`:
```hcl
aws_region   = "us-gov-west-1"
cluster_name = "eks-dev"
is_govcloud  = true
```

Create `environments/staging.tfvars`:
```hcl
aws_region   = "us-gov-west-1"
cluster_name = "eks-staging"
is_govcloud  = true
```

Create `environments/production.tfvars`:
```hcl
aws_region   = "us-gov-west-1"
cluster_name = "eks-production"
is_govcloud  = true
```

### 3. Configure Kubernetes Project

#### Create Branches for Environments

```bash
cd kubernetes-deployments

# Create dev branch
git checkout -b dev
git push origin dev

# Create staging branch
git checkout -b staging
git push origin staging

# Create production branch
git checkout -b production
git push origin production
```

#### Set GitLab Variables in Kubernetes Project

Go to Settings → CI/CD → Variables and add:

| Variable | Value | Protected | Masked | Environment |
|----------|-------|-----------|--------|-------------|
| `AWS_ACCESS_KEY_ID` | Your AWS access key | ✓ | ✗ | All |
| `AWS_SECRET_ACCESS_KEY` | Your AWS secret key | ✓ | ✓ | All |

**Note:** The following variables will be passed automatically from Terraform pipeline:
- `EFS_ID`
- `EFS_ACCESS_POINT_ID`
- `CLUSTER_NAME`
- `EFS_CSI_DRIVER_ROLE_ARN`
- `AWS_REGION`
- `ENVIRONMENT`

### 4. Configure Branch Protection

#### Terraform Project

Settings → Repository → Protected branches:
- Protect `main` branch: Maintainers can push, Developers can merge
- Protect tags matching `v*`: Maintainers only

#### Kubernetes Project

Settings → Repository → Protected branches:
- Protect `dev` branch: Developers can push
- Protect `staging` branch: Maintainers can push
- Protect `production` branch: Maintainers only

## Workflow

### Development Flow

```mermaid
graph LR
    A[Update Terraform] --> B[Push to develop]
    B --> C[Terraform Plan]
    C --> D[Manual: Apply Dev]
    D --> E[Export Outputs]
    E --> F[Trigger K8s Pipeline]
    F --> G[K8s Deploy to Dev]
```

### Staging Flow

```mermaid
graph LR
    A[Merge to main] --> B[Terraform Plan]
    B --> C[Manual: Apply Staging]
    C --> D[Export Outputs]
    D --> E[Trigger K8s Pipeline]
    E --> F[K8s Deploy to Staging]
```

### Production Flow

```mermaid
graph LR
    A[Create Git Tag] --> B[Terraform Plan]
    B --> C[Manual: Apply Production]
    C --> D[Export Outputs]
    D --> E[Trigger K8s Pipeline]
    E --> F[K8s Deploy to Production]
```

## Deployment Process

### Deploy to Dev

1. **Terraform Project:**
   ```bash
   git checkout develop
   # Make infrastructure changes
   git add .
   git commit -m "Update dev infrastructure"
   git push origin develop
   ```

2. **GitLab Pipeline:**
   - Validate → Plan → Manual approval → Apply
   - Automatically triggers K8s deployment

3. **Kubernetes Project:**
   - Receives infrastructure outputs
   - Builds manifests with EFS ID
   - Manual approval → Deploy to dev namespace

### Deploy to Staging

1. **Terraform Project:**
   ```bash
   git checkout main
   git merge develop
   git push origin main
   ```

2. **GitLab Pipeline:**
   - Plan → Manual approval → Apply
   - Triggers K8s staging deployment

### Deploy to Production

1. **Terraform Project:**
   ```bash
   git checkout main
   git tag -a v1.0.0 -m "Production release v1.0.0"
   git push origin v1.0.0
   ```

2. **GitLab Pipeline:**
   - Plan → Manual approval → Apply
   - Triggers K8s production deployment

## Manual K8s Deployment (Without Terraform Trigger)

If you need to deploy K8s changes without infrastructure changes:

```bash
cd kubernetes-deployments

# Set environment variables manually
export EFS_ID="fs-xxxxx"
export EFS_ACCESS_POINT_ID="fsap-xxxxx"
export CLUSTER_NAME="eks-dev"
export EFS_CSI_DRIVER_ROLE_ARN="arn:aws-us-gov:iam::xxx:role/xxx"
export AWS_REGION="us-gov-west-1"

# Update manifests
envsubst < k8s/base/storageclass.yaml.template > k8s/base/storageclass.yaml
envsubst < helm-values.yaml.template > helm-values.yaml

# Deploy
kustomize build k8s/overlays/dev | kubectl apply -f -
```

## Troubleshooting

### Terraform Pipeline Not Triggering K8s

Check:
1. `K8S_PIPELINE_TRIGGER_TOKEN` is correct
2. `K8S_PROJECT_URL` format: `https://gitlab.com/api/v4/projects/<PROJECT_ID>`
3. K8s project has matching branch (dev/staging/production)

```bash
# Test trigger manually
curl -X POST \
  -F token=<K8S_PIPELINE_TRIGGER_TOKEN> \
  -F ref=dev \
  -F "variables[EFS_ID]=fs-test" \
  "https://gitlab.com/api/v4/projects/<K8S_PROJECT_ID>/trigger/pipeline"
```

### K8s Pipeline Missing Variables

Variables are passed from Terraform pipeline. If missing:

1. Check Terraform `export:outputs` job logs
2. Verify curl command succeeded
3. Check K8s pipeline variables in GitLab UI

### EFS Mount Fails

1. Verify EFS ID in StorageClass:
   ```bash
   kubectl get sc efs-sc -o yaml | grep fileSystemId
   ```

2. Check if it matches Terraform output:
   ```bash
   cd terraform-infrastructure
   terraform output efs_id
   ```

## Security Best Practices

1. **Separate AWS Credentials:** Use different IAM users/roles for Terraform and K8s
2. **Least Privilege:** Terraform needs EC2/EKS/EFS, K8s only needs EKS read
3. **Protected Variables:** Mark all secrets as Protected and Masked
4. **Branch Protection:** Require approvals for main/production
5. **Audit Logs:** Enable GitLab audit events
6. **State Locking:** Use DynamoDB for Terraform state locking

## Cost Optimization

- Use shared EFS across environments with different access points
- Separate clusters per environment (better isolation)
- Use Spot instances for dev/staging node groups
- Enable EFS lifecycle policies

## Monitoring

### Terraform Deployments

```bash
# Check last deployment
curl --header "PRIVATE-TOKEN: <token>" \
  "https://gitlab.com/api/v4/projects/<PROJECT_ID>/pipelines?per_page=1"
```

### Kubernetes Deployments

```bash
# Check deployment status
kubectl get deployments -n dev
kubectl get deployments -n staging
kubectl get deployments -n production

# Check EFS mounts
kubectl get pvc --all-namespaces
```

## Rollback Procedures

### Rollback Terraform

```bash
# Revert to previous state
cd terraform-infrastructure
terraform state pull > backup.tfstate
# Manually edit or use previous version
terraform apply
```

### Rollback Kubernetes

Use GitLab pipeline rollback job or:

```bash
kubectl rollout undo deployment/efs-writer -n production
kubectl rollout status deployment/efs-writer -n production
```

## Additional Resources

- [GitLab Multi-Project Pipelines](https://docs.gitlab.com/ee/ci/pipelines/multi_project_pipelines.html)
- [GitLab Pipeline Triggers](https://docs.gitlab.com/ee/ci/triggers/)
- [Terraform Remote State](https://www.terraform.io/docs/language/state/remote.html)
- [Kustomize Best Practices](https://kubectl.docs.kubernetes.io/guides/config_management/components/)
