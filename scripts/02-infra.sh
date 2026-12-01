#!/usr/bin/env bash
# Create everything in Azure with Terraform, then point kubectl at the new cluster.
source "$(dirname "$0")/lib.sh"
require az terraform kubectl curl

[[ -f "$TF_DIR/backend.hcl" ]] || die "run 'make state' first"

TFVARS="$TF_DIR/terraform.tfvars"
if [[ ! -f "$TFVARS" ]]; then
  log "Writing terraform.tfvars (git-ignored)"
  cat >"$TFVARS" <<HCL
subscription_id = "$(az account show --query id -o tsv)"
github_repo     = "$GITHUB_REPO"
aks_admin_ip    = "$(curl -fsS https://ifconfig.me)/32"
HCL
fi
cat "$TFVARS"

terraform -chdir="$TF_DIR" init -input=false -backend-config=backend.hcl
terraform -chdir="$TF_DIR" plan -input=false -out=tfplan
echo
read -r -p "Apply this plan? It creates billable Azure resources (~\$7/day). [y/N] " answer
[[ "$answer" == "y" || "$answer" == "Y" ]] || die "Cancelled"
terraform -chdir="$TF_DIR" apply -input=false tfplan

log "Connecting kubectl to the cluster"
az aks get-credentials -g "$(tf_out resource_group)" -n "$(tf_out aks_name)" --overwrite-existing
kubectl get nodes
ok "Infrastructure ready. Next: make platform"
