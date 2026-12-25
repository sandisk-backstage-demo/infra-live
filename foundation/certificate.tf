# Demo CA and wildcard certificate. The CA private key lives only in this
# (foundation) state. Acceptable for a demo; a real Sandisk CA would issue
# the certificate instead.

resource "tls_private_key" "ca" {
  algorithm = "RSA"
  rsa_bits  = 2048
}

resource "tls_self_signed_cert" "ca" {
  private_key_pem       = tls_private_key.ca.private_key_pem
  is_ca_certificate     = true
  validity_period_hours = 8760
  allowed_uses          = ["cert_signing", "crl_signing"]

  subject {
    common_name  = "Sandisk Demo Internal CA"
    organization = "Sandisk Backstage Demo"
  }
}

resource "tls_private_key" "wildcard" {
  algorithm = "RSA"
  rsa_bits  = 2048
}

resource "tls_cert_request" "wildcard" {
  private_key_pem = tls_private_key.wildcard.private_key_pem
  dns_names       = ["*.${var.private_zone_name}", var.private_zone_name]

  subject {
    common_name  = "*.${var.private_zone_name}"
    organization = "Sandisk Backstage Demo"
  }
}

resource "tls_locally_signed_cert" "wildcard" {
  cert_request_pem      = tls_cert_request.wildcard.cert_request_pem
  ca_private_key_pem    = tls_private_key.ca.private_key_pem
  ca_cert_pem           = tls_self_signed_cert.ca.cert_pem
  validity_period_hours = 8760
  allowed_uses          = ["digital_signature", "key_encipherment", "server_auth"]
}

resource "aws_acm_certificate" "wildcard" {
  private_key       = tls_private_key.wildcard.private_key_pem
  certificate_body  = tls_locally_signed_cert.wildcard.cert_pem
  certificate_chain = tls_self_signed_cert.ca.cert_pem

  tags = {
    Name = "${var.name_prefix}-wildcard-${replace(var.private_zone_name, ".", "-")}"
  }

  lifecycle {
    create_before_destroy = true
  }
}
