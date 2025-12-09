# Project Structure Overview

This repository contains both Terraform infrastructure and Kubernetes deployment configurations. For production use, these should be split into separate GitLab projects.

## Current Structure (Single Repo)

```
.
├── terraform/                          # Terraform Infrastructure
│   ├── .gitlab-ci.yml                 # Terraform CI/CD pipeline
│   ├── environments/
│   │   ├── dev.tfvars
│   │   ├── staging.tfvars
│   │   └── production.tfvars
│   └── (move main.tf, variables.tf, outputs.tf here)
│
├── k8s/                                # Kubernetes Manifests
│   ├── base/
│   │   ├── kustomization.yaml
│   │   ├── storageclass.yaml.template
│   │   ├── pvc.yaml
│   │   └── deployment.yaml
│   └── overlays/
│       ├── dev/
│       ├── staging/
│       └── production/
│
├── .gitlab-ci.yml                      # Kubernetes CI/CD pipeline
├── helm-values.yaml.template
├── MULTI-PROJECT-SETUP.md             # Guide for splitting projects
└── README.md
```

## Recommended Structure (Multi-Project)

### Project 1: terraform-infrastructure

```
terraform-infrastructure/
├── .gitlab-ci.yml
├── main.tf
├── variables.tf
├── outputs.tf
├── environments/
│   ├── dev.tfvars
│   ├── staging.tfvars
│   └── production.tfvars
├── README.md
└── PRODUCTION-DEPLOYMENT.md
```

**Purpose:** Manages AWS infrastructure (VPC, EKS, EFS, IAM)

**Branches:**
- `develop` → Dev environment
- `main` → Staging environment
- `tags (v*)` → Production environment

### Project 2: kubernetes-deployments

```
kubernetes-deployments/
├── .gitlab-ci.yml
├── k8s/
│   ├── base/
│   │   ├── kustomization.yaml
│   │   ├── storageclass.yaml.template
│   │   ├── pvc.yaml
│   │   └── deployment.yaml
│   └── overlays/
│       ├── dev/
│       ├── staging/
│       └── production/
├── helm-values.yaml.template
├── k8s/README.md
└── MULTI-PROJECT-SETUP.md
```

**Purpose:** Manages Kubernetes workloads and configurations

**Branches:**
- `dev` → Dev namespace
- `staging` → Staging namespace
- `production` → Production namespace

## Migration Steps

### Option 1: Split into Separate Projects (Recommended)

```bash
# 1. Create new Terraform project
mkdir terraform-infrastructure
cd terraform-infrastructure
git init

# Copy Terraform files
cp ../main.tf .
cp ../variables.tf .
cp ../outputs.tf .
cp -r ../terraform/.gitlab-ci.yml .
cp -r ../terraform/environments .

git add .
git commit -m "Initial Terraform infrastructure"
git remote add origin <terraform-project-url>
git push -u origin main

# 2. Create new Kubernetes project
mkdir kubernetes-deployments
cd kubernetes-deployments
git init

# Copy K8s files
cp -r ../k8s .
cp ../.gitlab-ci.yml .
cp ../helm-values.yaml.template .
cp ../k8s/README.md .
cp ../MULTI-PROJECT-SETUP.md .

# Create environment branches
git add .
git commit -m "Initial Kubernetes deployments"
git remote add origin <k8s-project-url>
git push -u origin main

git checkout -b dev
git push origin dev

git checkout -b staging
git push origin staging

git checkout -b production
git push origin production
```

### Option 2: Keep in Single Repo (Development/Testing)

If you want to keep everything in one repo for now:

1. Move Terraform files to `terraform/` directory
2. Keep K8s files in `k8s/` directory
3. Use different CI/CD pipelines based on file changes

```yaml
# .gitlab-ci.yml (root)
include:
  - local: terraform/.gitlab-ci.yml
    rules:
      - changes:
          - terraform/**/*
  - local: k8s/.gitlab-ci.yml
    rules:
      - changes:
          - k8s/**/*
```

## File Organization

### Files to Move to Terraform Project

- `main.tf`
- `variables.tf`
- `outputs.tf`
- `terraform.tfvars.example`
- `PRODUCTION-DEPLOYMENT.md`
- `govcloud-notes.md`
- `terraform/.gitlab-ci.yml` → `.gitlab-ci.yml`
- `terraform/environments/`

### Files to Move to Kubernetes Project

- `k8s/` (entire directory)
- `.gitlab-ci.yml` (current one)
- `helm-values.yaml.template`
- `kubernetes-manifests.yaml` (for reference)
- `k8s/README.md`
- `MULTI-PROJECT-SETUP.md`

### Files to Keep in Both (Documentation)

- `README.md` (customize for each project)

## Environment Variables Setup

### Terraform Project Variables

```bash
# Required
AWS_ACCESS_KEY_ID
AWS_SECRET_ACCESS_KEY
TF_STATE_BUCKET

# For triggering K8s pipeline
K8S_PIPELINE_TRIGGER_TOKEN
K8S_PROJECT_URL
```

### Kubernetes Project Variables

```bash
# Required
AWS_ACCESS_KEY_ID
AWS_SECRET_ACCESS_KEY

# Passed from Terraform (automatic)
EFS_ID
EFS_ACCESS_POINT_ID
CLUSTER_NAME
EFS_CSI_DRIVER_ROLE_ARN
AWS_REGION
ENVIRONMENT
```

## Benefits of Multi-Project Setup

1. **Separation of Concerns:** Infrastructure and application deployments are independent
2. **Access Control:** Different teams can manage infrastructure vs applications
3. **Deployment Frequency:** Deploy K8s changes without touching infrastructure
4. **Rollback Isolation:** Rollback apps without affecting infrastructure
5. **Audit Trail:** Clear separation of infrastructure vs application changes
6. **CI/CD Efficiency:** Faster pipelines (only run what changed)

## When to Use Single Repo

- Small teams (1-3 people)
- Development/testing environments
- Proof of concepts
- Learning/training purposes

## When to Use Multi-Project

- Production environments
- Multiple teams
- Compliance requirements
- Frequent application deployments
- Need for separate access controls

## Next Steps

1. Review `MULTI-PROJECT-SETUP.md` for detailed setup instructions
2. Decide on single vs multi-project approach
3. Configure GitLab variables
4. Set up branch protection rules
5. Test deployment pipeline in dev environment
6. Document any custom workflows for your team

## Support

For questions or issues:
1. Check `MULTI-PROJECT-SETUP.md` troubleshooting section
2. Review GitLab pipeline logs
3. Verify AWS permissions and connectivity
4. Check Kubernetes events and pod logs
