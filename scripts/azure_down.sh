#!/usr/bin/env bash
# Delete everything scripts/azure_up.sh created.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/../infra/terraform"
terraform destroy -var alert_email=unused@example.com -var client_ip=203.0.113.7 -var budget_start=2027-01-01T00:00:00Z "$@"
left="$(terraform state list | wc -l | tr -d ' ')"
echo "resources left in the Terraform state: $left"
[ "$left" -eq 0 ]
