output "cluster_endpoint" {
  description = "EKS cluster endpoint"
  value       = aws_eks_cluster.main.endpoint
}

output "cluster_name" {
  description = "EKS cluster name"
  value       = aws_eks_cluster.main.name
}

output "cluster_security_group_id" {
  description = "Security group ID attached to the EKS cluster"
  value       = aws_security_group.cluster.id
}

output "efs_id" {
  description = "EFS file system ID"
  value       = aws_efs_file_system.main.id
}

output "efs_access_point_id" {
  description = "EFS access point ID"
  value       = aws_efs_access_point.main.id
}

output "configure_kubectl" {
  description = "Command to configure kubectl"
  value       = "aws eks update-kubeconfig --region ${var.aws_region} --name ${aws_eks_cluster.main.name}"
}

output "efs_csi_driver_role_arn" {
  description = "IAM role ARN for EFS CSI driver (use in helm-values.yaml)"
  value       = aws_iam_role.efs_csi_driver.arn
}

output "oidc_provider_arn" {
  description = "OIDC provider ARN"
  value       = aws_iam_openid_connect_provider.cluster.arn
}

output "deployment_commands" {
  description = "Commands to deploy EFS CSI driver and test workloads"
  value       = <<-EOT
    # 1. Configure kubectl
    ${output.configure_kubectl.value}
    
    # 2. Install EFS CSI Driver with Helm
    helm repo add aws-efs-csi-driver https://kubernetes-sigs.github.io/aws-efs-csi-driver/
    helm repo update
    
    # Update helm-values.yaml with the role ARN:
    # Replace ${EFS_CSI_DRIVER_ROLE_ARN} with: ${aws_iam_role.efs_csi_driver.arn}
    
    helm upgrade --install aws-efs-csi-driver aws-efs-csi-driver/aws-efs-csi-driver \
      --namespace kube-system \
      -f helm-values.yaml
    
    # 3. Verify CSI driver is running
    kubectl get pods -n kube-system -l app.kubernetes.io/name=aws-efs-csi-driver
    
    # 4. Update kubernetes-manifests.yaml with EFS details:
    # Replace ${EFS_ID} with: ${aws_efs_file_system.main.id}
    # Replace ${EFS_ACCESS_POINT_ID} with: ${aws_efs_access_point.main.id}
    
    # 5. Deploy test workloads
    kubectl apply -f kubernetes-manifests.yaml
    
    # 6. Verify mounts are working
    kubectl get pvc
    kubectl get pods
    kubectl logs efs-app-static
    kubectl logs efs-app-dynamic
    kubectl logs -l app=efs-writer --tail=20
  EOT
}
