#!/usr/bin/env bash
# Cluster add-ons: Envoy Gateway (public entry point), Prometheus + Grafana, Argo CD.
source "$(dirname "$0")/lib.sh"
require helm kubectl

ENVOY_GATEWAY_VERSION=1.10.0
KPS_VERSION=94.3.0
ARGOCD_VERSION=10.20.2

helm repo add prometheus-community https://prometheus-community.github.io/helm-charts --force-update >/dev/null
helm repo add argo https://argoproj.github.io/argo-helm --force-update >/dev/null
helm repo update >/dev/null

log "Envoy Gateway $ENVOY_GATEWAY_VERSION"
helm upgrade --install eg oci://docker.io/envoyproxy/gateway-helm --version "$ENVOY_GATEWAY_VERSION" \
  -n envoy-gateway-system --create-namespace --wait --timeout 10m
kubectl apply -f "$REPO_ROOT/k8s/platform/gateway.yaml"
kubectl wait --for=condition=Programmed gateway/public -n gateway --timeout=10m

log "kube-prometheus-stack $KPS_VERSION"
helm upgrade --install monitoring prometheus-community/kube-prometheus-stack --version "$KPS_VERSION" \
  -n monitoring --create-namespace --wait --timeout 15m \
  --set alertmanager.enabled=false \
  --set prometheus.prometheusSpec.serviceMonitorSelectorNilUsesHelmValues=false

log "Argo CD $ARGOCD_VERSION"
helm upgrade --install argocd argo/argo-cd --version "$ARGOCD_VERSION" \
  -n argocd --create-namespace --wait --timeout 10m

ok "Gateway IP: $(kubectl get gateway public -n gateway -o jsonpath='{.status.addresses[0].value}')"
ok "Platform ready. Next: make configure"
