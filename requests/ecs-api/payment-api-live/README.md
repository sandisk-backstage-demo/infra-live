# ECS API request: payment-api-live

Requested by `amitvaja-prama` from the Sandisk Developer Portal. Owning team: `group:default/payments`. Approver: `amitvaja-prama`.

| Setting | Value |
|---|---|
| Environment | `dev` |
| Task size | `small` (small = 0.25 vCPU / 0.5 GB, medium = 0.5 vCPU / 1 GB), 1 task by default |
| Database | RDS PostgreSQL, `db.t4g.micro` |
| App repository | https://github.com/sandisk-backstage-demo/payment-api-live |
| Service URL | https://payment-api-live.demo.sandisk.internal (internal only) |
| Tags | business_unit `Flash`, department `Cloud-Infrastructure` (`1001`), application `payment-api` |

## What happens next

1. GitHub Actions posts the plan, the policy result and the cost estimate on this pull request.
2. The manager approves and merges.
3. `apply.yml` creates the ECR repository, ECS cluster `payment-api-live-dev`, service `payment-api-live`, the internal ALB, the DNS record and the database with its managed secret.
4. `apply.yml` then starts `build.yml` in the app repository. It builds the image, pushes `:latest` and rolls the service.

The database password is created by RDS in Secrets Manager. It is never in this repository, the Terraform state, the Actions logs or Backstage.

## Open the API from a laptop

The ALB is internal. Use SSM port forwarding through the helper instance:

```bash
aws ssm start-session --target <sbd-ssm-helper instance id> --region us-east-1 \
  --document-name AWS-StartPortForwardingSessionToRemoteHost \
  --parameters '{"host":["payment-api-live.demo.sandisk.internal"],"portNumber":["443"],"localPortNumber":["8443"]}'
```

- Add `127.0.0.1 payment-api-live.demo.sandisk.internal` to the hosts file.
- Trust the demo CA certificate (`demo_ca_cert_pem` from the foundation) in the system trust store, then restart the browser.
- Open `https://payment-api-live.demo.sandisk.internal:8443/`. The JSON shows `db_time`.
