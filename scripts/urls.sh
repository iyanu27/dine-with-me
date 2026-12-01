#!/usr/bin/env bash
# Where everything is, and the passwords you need.
source "$(dirname "$0")/lib.sh"
require kubectl terraform az

IP=$(kubectl get gateway public -n gateway -o jsonpath='{.status.addresses[0].value}' 2>/dev/null || true)
secret() { kubectl get secret "$2" -n "$1" -o jsonpath="{.data.$3}" 2>/dev/null | base64 -d; }

echo "Stage customer : http://stage.$IP.nip.io"
echo "Stage kitchen  : http://stage.$IP.nip.io/kitchen"
echo "Prod customer  : http://$IP.nip.io"
echo "Prod kitchen   : http://$IP.nip.io/kitchen"
echo "Kitchen password: $(az keyvault secret show --vault-name "$(tf_out key_vault_name)" -n kitchen-password --query value -o tsv)"
echo
echo "Argo CD : kubectl port-forward svc/argocd-server -n argocd 8443:443   → https://localhost:8443"
echo "          user admin, password $(secret argocd argocd-initial-admin-secret password)"
echo "Grafana : kubectl port-forward svc/monitoring-grafana -n monitoring 3000:80 → http://localhost:3000"
echo "          user admin, password $(secret monitoring monitoring-grafana admin-password)"
