#!/bin/bash
# Script to update EFS ID in Kustomize manifests

set -e

echo "Updating EFS ID in Kustomize manifests..."

# Check if terraform is available
if ! command -v terraform &> /dev/null; then
    echo "Error: terraform not found. Please install terraform."
    exit 1
fi

# Get EFS ID from Terraform output
EFS_ID=$(terraform output -raw efs_id 2>/dev/null)

if [ -z "$EFS_ID" ]; then
    echo "Error: Could not get EFS ID from terraform output"
    echo "Make sure you've run 'terraform apply' first"
    exit 1
fi

echo "Found EFS ID: $EFS_ID"

# Update storageclass.yaml
STORAGECLASS_FILE="k8s/base/storageclass.yaml"

if [ ! -f "$STORAGECLASS_FILE" ]; then
    echo "Error: $STORAGECLASS_FILE not found"
    exit 1
fi

# Backup original file
cp "$STORAGECLASS_FILE" "${STORAGECLASS_FILE}.bak"

# Replace placeholder with actual EFS ID
sed -i.tmp "s/PLACEHOLDER_EFS_ID/$EFS_ID/g" "$STORAGECLASS_FILE"
rm -f "${STORAGECLASS_FILE}.tmp"

echo "✓ Updated $STORAGECLASS_FILE"
echo ""
echo "Verification:"
grep "fileSystemId:" "$STORAGECLASS_FILE"
echo ""
echo "Backup saved to: ${STORAGECLASS_FILE}.bak"
echo ""
echo "You can now deploy with:"
echo "  kustomize build k8s/overlays/dev | kubectl apply -f -"
