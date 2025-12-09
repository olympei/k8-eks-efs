variable "aws_region" {
  description = "AWS region"
  type        = string
  default     = "us-gov-west-1"
}

variable "cluster_name" {
  description = "EKS cluster name"
  type        = string
  default     = "my-eks-cluster"
}

variable "is_govcloud" {
  description = "Whether deploying to GovCloud"
  type        = bool
  default     = true
}
