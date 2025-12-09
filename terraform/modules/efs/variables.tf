variable "name" {
  description = "Name prefix for EFS resources"
  type        = string
}

variable "vpc_id" {
  description = "VPC ID"
  type        = string
}

variable "vpc_cidr" {
  description = "VPC CIDR block"
  type        = string
}

variable "subnet_ids" {
  description = "Subnet IDs for EFS mount targets"
  type        = list(string)
}

variable "encrypted" {
  description = "Enable encryption at rest"
  type        = bool
  default     = true
}

variable "enable_encryption" {
  description = "Enable KMS encryption"
  type        = bool
  default     = false
}

variable "transition_to_ia" {
  description = "Lifecycle policy transition to IA"
  type        = string
  default     = "AFTER_30_DAYS"
}

variable "posix_uid" {
  description = "POSIX user ID"
  type        = number
  default     = 1000
}

variable "posix_gid" {
  description = "POSIX group ID"
  type        = number
  default     = 1000
}

variable "root_directory_path" {
  description = "Root directory path for access point"
  type        = string
  default     = "/data"
}

variable "root_directory_permissions" {
  description = "Root directory permissions"
  type        = string
  default     = "755"
}

variable "oidc_provider_arn" {
  description = "OIDC provider ARN for IRSA"
  type        = string
}

variable "oidc_provider_url" {
  description = "OIDC provider URL"
  type        = string
}

variable "node_iam_role_name" {
  description = "Node IAM role name for backward compatibility"
  type        = string
  default     = ""
}

variable "tags" {
  description = "Additional tags"
  type        = map(string)
  default     = {}
}
