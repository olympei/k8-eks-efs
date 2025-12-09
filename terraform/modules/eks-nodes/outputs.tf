output "node_group_id" {
  description = "EKS node group ID"
  value       = aws_eks_node_group.main.id
}

output "node_group_arn" {
  description = "EKS node group ARN"
  value       = aws_eks_node_group.main.arn
}

output "node_iam_role_arn" {
  description = "IAM role ARN for nodes"
  value       = aws_iam_role.node.arn
}

output "node_iam_role_name" {
  description = "IAM role name for nodes"
  value       = aws_iam_role.node.name
}

output "node_security_group_id" {
  description = "Security group ID for nodes"
  value       = aws_security_group.node.id
}
