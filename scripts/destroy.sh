#!/usr/bin/env bash
# Delete everything Terraform created (the cluster, its load balancer, the database, Key Vault...).
# The Terraform state storage (rg-dine-tfstate) is kept; delete it with: az group delete -n rg-dine-tfstate
source "$(dirname "$0")/lib.sh"
require terraform
terraform -chdir="$TF_DIR" destroy
ok "Destroyed. Check nothing is left: az group list -o table"
