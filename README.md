# Ledgerline

Ledgerline is a client payments settlement service. It settles client cash payments (deposits, withdrawals and transfers) received from the payments gateway against the client cash ledger, and produces client cash statements.

Requirements for Ledgerline are in Confluence. Decisions that change them are tracked in Jira.

## Layout

```
terraform/                     AWS: ledger database, payments queue, statements storage, keys, IAM, images, certificate
  environments/production.backend.hcl
helm/ledgerline/               Kubernetes: API, worker, idempotency cache and their policies
.github/workflows/validate.yml terraform validate, helm lint, Kubernetes schema check
```

## Components

| Where | Component | Purpose |
|---|---|---|
| AWS | `aws_db_instance.ledger` | PostgreSQL client cash ledger |
| AWS | `aws_sqs_queue.payments` | Payment events from the payments gateway, with a dead-letter queue |
| AWS | `aws_s3_bucket.statements` | Client cash statements |
| AWS | `aws_iam_role.workload` | IAM roles for ledgerline-api and ledgerline-worker |
| AWS | `aws_ecr_repository.images` | Container images |
| AWS | `aws_acm_certificate.ingress` | TLS certificate for the internal load balancer |
| K8s | `ledgerline-api` | Ledgerline API behind an internal load balancer |
| K8s | `ledgerline-worker` | Settlement run and statement generation |
| K8s | `idempotency-cache` | Redis, prevents duplicate settlement |

## Deploy

Production is deployed with the variable defaults in `terraform/variables.tf` and with `helm/ledgerline/values.yaml`.

```
cd terraform
terraform init -backend-config=environments/production.backend.hcl
terraform apply

helm upgrade --install ledgerline helm/ledgerline -n ledgerline
```
