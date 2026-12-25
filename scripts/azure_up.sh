#!/usr/bin/env bash
# Deploy to Azure. Terraform shows the plan and asks before it creates anything.
# Needs an Azure sign-in (az login) and ARM_SUBSCRIPTION_ID.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
: "${ARM_SUBSCRIPTION_ID:?set the Azure subscription id}"
: "${ALERT_EMAIL:?set the address for budget alerts}"
: "${CLIENT_IP:?set the public IPv4 address of this computer}"
./scripts/package_function.sh
tf() { terraform -chdir=infra/terraform "$@"; }
args=(-var "alert_email=$ALERT_EMAIL" -var "client_ip=$CLIENT_IP" -var "budget_start=$(date -u +%Y-%m-01T00:00:00Z)" "$@")
tf init -input=false
# The subscription comes last: Event Grid checks that the Function answers.
if ! tf state list 2>/dev/null | grep -q azurerm_eventgrid_event_subscription; then
  tf apply -var subscribe=false "${args[@]}"
fi
az functionapp deployment source config-zip --subscription "$ARM_SUBSCRIPTION_ID" --src build/function.zip \
  -g "$(tf output -raw resource_group)" -n "$(tf output -raw function_app)" -o none
tf apply "${args[@]}"
cat <<'NOTE'
Point the pipeline at Azure with:
  export DB_DSN="$(terraform -chdir=infra/terraform output -raw db_dsn)"
  export EVENTGRID_ENDPOINT="$(terraform -chdir=infra/terraform output -raw eventgrid_endpoint)"
  export EVENTGRID_KEY="$(terraform -chdir=infra/terraform output -raw eventgrid_key)"
NOTE
