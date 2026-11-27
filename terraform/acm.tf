# Private CA and certificate for the internal load balancer in front of ledgerline-api

resource "aws_acmpca_certificate_authority" "internal" {
  type = "ROOT"

  certificate_authority_configuration {
    key_algorithm     = "EC_prime256v1"
    signing_algorithm = "SHA256WITHECDSA"

    subject {
      common_name  = "Northbridge Ledgerline Internal CA"
      organization = "Northbridge Bank"
    }
  }

  permanent_deletion_time_in_days = 30
}

resource "aws_acmpca_certificate" "internal_root" {
  certificate_authority_arn   = aws_acmpca_certificate_authority.internal.arn
  certificate_signing_request = aws_acmpca_certificate_authority.internal.certificate_signing_request
  signing_algorithm           = "SHA256WITHECDSA"
  template_arn                = "arn:aws:acm-pca:::template/RootCACertificate/V1"

  validity {
    type  = "YEARS"
    value = 10
  }
}

resource "aws_acmpca_certificate_authority_certificate" "internal" {
  certificate_authority_arn = aws_acmpca_certificate_authority.internal.arn
  certificate               = aws_acmpca_certificate.internal_root.certificate
  certificate_chain         = aws_acmpca_certificate.internal_root.certificate_chain
}

# Private certificate issued by ACM from the CA; ACM renews it automatically
resource "aws_acm_certificate" "ingress" {
  domain_name               = var.ingress_host
  certificate_authority_arn = aws_acmpca_certificate_authority.internal.arn

  lifecycle {
    create_before_destroy = true
  }

  depends_on = [
    aws_acmpca_certificate_authority_certificate.internal,
    aws_acmpca_permission.acm_renewal,
  ]
}

# Lets ACM renew the private certificate automatically
resource "aws_acmpca_permission" "acm_renewal" {
  certificate_authority_arn = aws_acmpca_certificate_authority.internal.arn
  principal                 = "acm.amazonaws.com"
  actions                   = ["IssueCertificate", "GetCertificate", "ListPermissions"]
}
