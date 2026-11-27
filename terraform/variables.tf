# Defaults are the production values. Production is deployed with these defaults.

variable "region" {
  description = "AWS region for Ledgerline"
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
  default     = "ledgerline.payments.internal"
}

# Platform inputs: the VPC and the EKS cluster Ledgerline runs on

variable "vpc_id" {
  description = "VPC for Ledgerline"
  type        = string
  default     = "vpc-0a7c3e91d2b4f6081"
}

variable "private_subnet_ids" {
  description = "Private subnets for the ledger database (one per AZ)"
  type        = list(string)
  default     = ["subnet-0b1e4c7a9d3f52610", "subnet-0c2f5d8b0e4a63721", "subnet-0d3a6e9c1f5b74832"]
}

variable "eks_node_security_group_id" {
  description = "Security group of the EKS worker nodes"
  type        = string
  default     = "sg-0e4b7f0d2a6c85943"
}

variable "eks_oidc_provider_arn" {
  description = "IAM OIDC provider of the EKS cluster, for workload IAM roles"
  type        = string
  default     = "arn:aws:iam::412907381556:oidc-provider/oidc.eks.us-east-1.amazonaws.com/id/5F2A9C7E1B4D8036A2E9C4F7B1D3A6E8"
}

variable "payments_gateway_role_arn" {
  description = "IAM role of the payments gateway that publishes payment events"
  type        = string
  default     = "arn:aws:iam::412907381556:role/payments-gateway-production"
}

variable "alert_email" {
  description = "Payments Engineering address for dead-letter queue alerts"
  type        = string
  default     = "payments-engineering@example.com"
}

variable "db_instance_class" {
  description = "Instance class for the ledger database"
  type        = string
  default     = "db.r6g.large"
}
