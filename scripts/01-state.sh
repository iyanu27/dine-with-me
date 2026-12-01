#!/usr/bin/env bash
# One-time: a storage account that holds Terraform's state file.
# Terraform can't create the place it stores its own state, so this is done with the CLI.
source "$(dirname "$0")/lib.sh"
require az

LOCATION="${LOCATION:-westeurope}"
RG=rg-dine-tfstate
BACKEND_FILE="$TF_DIR/backend.hcl"

if [[ -f "$BACKEND_FILE" ]]; then
  ok "State backend already configured ($BACKEND_FILE)"
  cat "$BACKEND_FILE"
  exit 0
fi

SA="stdinetf$(LC_ALL=C tr -dc 'a-z0-9' </dev/urandom | head -c 8)"
log "Creating resource group $RG and storage account $SA in $LOCATION"
az group create -n "$RG" -l "$LOCATION" -o none
az storage account create -n "$SA" -g "$RG" -l "$LOCATION" --sku Standard_LRS \
  --min-tls-version TLS1_2 --allow-blob-public-access false -o none
az storage container create -n tfstate --account-name "$SA" -o none

cat >"$BACKEND_FILE" <<HCL
resource_group_name  = "$RG"
storage_account_name = "$SA"
container_name       = "tfstate"
key                  = "dine.tfstate"
HCL
ok "Wrote $BACKEND_FILE (git-ignored)"
