#!/usr/bin/env bash
# Deploy to Azure. Terraform shows the plan and asks before it creates anything.
# Needs an Azure sign-in (az login) and ARM_SUBSCRIPTION_ID.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
: "${ARM_SUBSCRIPTION_ID:?set the Azure subscription id}"
: "${ALERT_EMAIL:?set the address for budget alerts}"
: "${CLIENT_IP:?set the public IPv4 address of this computer}"
./scripts/package_function.sh
cd infra/terraform
terraform init -input=false
terraform apply -var "alert_email=$ALERT_EMAIL" -var "client_ip=$CLIENT_IP" \
  -var "budget_start=$(date -u +%Y-%m-01T00:00:00Z)" "$@"
cat <<'NOTE'
Point the pipeline at Azure with:
  export DB_DSN="$(terraform -chdir=infra/terraform output -raw db_dsn)"
  export EVENTGRID_ENDPOINT="$(terraform -chdir=infra/terraform output -raw eventgrid_endpoint)"
  export EVENTGRID_KEY="$(terraform -chdir=infra/terraform output -raw eventgrid_key)"
NOTE
