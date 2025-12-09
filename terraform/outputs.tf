output "vpc_id" {
  description = "VPC ID"
  value       = module.vpc.vpc_id
}

output "cluster_name" {
  description = "EKS cluster name"
  value       = module.eks.cluster_name
}

output "cluster_endpoint" {
  description = "EKS cluster endpoint"
  value       = module.eks.cluster_endpoint
}

output "cluster_security_group_id" {
  description = "Security group ID attached to the EKS cluster"
  value       = module.eks.cluster_security_group_id
}

output "efs_id" {
  description = "EFS file system ID"
  value       = module.efs.efs_id
}

output "efs_access_point_id" {
  description = "EFS access point ID"
  value       = module.efs.efs_access_point_id
}

output "efs_csi_driver_role_arn" {
  description = "IAM role ARN for EFS CSI driver (use in helm-values.yaml)"
  value       = module.efs.efs_csi_driver_role_arn
}

output "oidc_provider_arn" {
  description = "OIDC provider ARN"
  value       = module.eks.oidc_provider_arn
}

output "configure_kubectl" {
  description = "Command to configure kubectl"
  value       = "aws eks update-kubeconfig --region ${var.aws_region} --name ${module.eks.cluster_name}"
}

output "deployment_commands" {
  description = "Commands to deploy EFS CSI driver and test workloads"
  value       = <<-EOT
    # 1. Configure kubectl
    ${self.configure_kubectl}
    
    # 2. Install EFS CSI Driver with Helm
    helm repo add aws-efs-csi-driver https://kubernetes-sigs.github.io/aws-efs-csi-driver/
    helm repo update
    
    # Update helm-values.yaml with the role ARN:
    # Replace $${EFS_CSI_DRIVER_ROLE_ARN} with: ${module.efs.efs_csi_driver_role_arn}
    
    helm upgrade --install aws-efs-csi-driver aws-efs-csi-driver/aws-efs-csi-driver \
      --namespace kube-system \
      -f helm-values.yaml
    
    # 3. Verify CSI driver is running
    kubectl get pods -n kube-system -l app.kubernetes.io/name=aws-efs-csi-driver
    
    # 4. Update kubernetes-manifests.yaml with EFS details:
    # Replace $${EFS_ID} with: ${module.efs.efs_id}
    # Replace $${EFS_ACCESS_POINT_ID} with: ${module.efs.efs_access_point_id}
    
    # 5. Deploy test workloads
    kubectl apply -f kubernetes-manifests.yaml
    
    # 6. Verify mounts are working
    kubectl get pvc
    kubectl get pods
  EOT
}
