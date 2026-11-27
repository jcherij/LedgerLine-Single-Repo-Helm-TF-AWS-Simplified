# Ledgerline

Ledgerline is Meridian Capital's client payments settlement service. It settles client cash payments (deposits, withdrawals and transfers) received from the payments gateway against the client cash ledger, and produces client cash statements.

Design and standards for this service are kept in Confluence (Finance space). Decisions that change them are tracked in Jira.

Everything the service owns is defined in this repository. It runs on the platform team's VPC and EKS cluster, which are passed in as variables.

## Layout

```
terraform/                     AWS: ledger database, payments queue, statements storage, keys, IAM, images, certificate
  environments/production.tfvars
helm/ledgerline/       Kubernetes: API, worker, idempotency cache and their policies
  values-production.yaml
.github/workflows/validate.yml terraform validate, helm lint, Kubernetes schema check
```

## Components

| Where | Component | Purpose |
|---|---|---|
| AWS | `aws_db_instance.ledger` | PostgreSQL ledger of settled transactions, IAM database auth |
| AWS | `aws_sqs_queue.payments` | Payment events from the payments gateway, with a dead-letter queue and alarm |
| AWS | `aws_s3_bucket.statements` | Customer statements, encrypted with `aws_kms_key.statements` |
| AWS | `aws_s3_bucket.statements_dr` | Disaster-recovery copy of statements |
| AWS | `aws_iam_role.workload` | One role per workload, assumed through its service account |
| AWS | `aws_ecr_repository.images` | Images for the API, the worker and the mirrored Redis image |
| AWS | `aws_acm_certificate.ingress` | TLS certificate for the internal load balancer |
| K8s | `ledgerline-api` | Ledgerline API behind an internal ALB, with a disruption budget |
| K8s | `ledgerline-worker` | Nightly settlement run and statement generation |
| K8s | `idempotency-cache` | Redis with password and TLS, prevents duplicate settlement |
| K8s | `ledgerline` NetworkPolicy | Default deny, with only the listed traffic allowed |

## Before you deploy

- The EKS cluster needs the AWS Load Balancer Controller, the EBS CSI driver, external-dns, and the VPC CNI with `enableNetworkPolicy=true`.
- Label the `ledgerline` namespace for Pod Security: `pod-security.kubernetes.io/enforce=restricted`.
- The database users `ledgerline_api` and `ledgerline_worker` (granted `rds_iam`) are created by the application's migrations.
- The chart generates the Redis password and the internal TLS certificates on first install. To rotate them, delete the secret, run `helm upgrade`, then `kubectl rollout restart` the API and the cache.

## Deploy

```
cd terraform
terraform init -backend-config=environments/production.backend.hcl
terraform apply -var-file=environments/production.tfvars

# Copy the Terraform outputs into helm/ledgerline/values-production.yaml, then:
helm upgrade --install ledgerline helm/ledgerline \
  -n ledgerline --create-namespace -f helm/ledgerline/values-production.yaml
```
