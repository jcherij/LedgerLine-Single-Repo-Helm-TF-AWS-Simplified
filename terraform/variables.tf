variable "region" {
  description = "Primary AWS region"
  type        = string
  default     = "eu-central-1"
}

variable "dr_region" {
  description = "Region for the disaster-recovery copy of statements"
  type        = string
  default     = "us-east-1"
}

variable "environment" {
  description = "Deployment environment"
  type        = string
  default     = "production"
}

variable "namespace" {
  description = "Kubernetes namespace the Helm chart is installed into"
  type        = string
  default     = "ledgerline"
}

variable "ingress_host" {
  description = "Internal hostname for the Ledgerline API"
  type        = string
  default     = "ledgerline.northbridge.internal"
}

# Platform inputs: the VPC and the EKS cluster this service runs on

variable "vpc_id" {
  description = "VPC for Ledgerline"
  type        = string
}

variable "private_subnet_ids" {
  description = "Private subnets for the ledger database (one per AZ)"
  type        = list(string)
}

variable "eks_node_security_group_id" {
  description = "Security group of the EKS worker nodes"
  type        = string
}

variable "eks_oidc_provider_arn" {
  description = "IAM OIDC provider of the EKS cluster, for workload IAM roles"
  type        = string
}

variable "payments_gateway_role_arn" {
  description = "IAM role of the payments gateway that publishes payment events"
  type        = string
}

variable "db_instance_class" {
  description = "Instance class for the ledger database"
  type        = string
  default     = "db.r6g.large"
}
