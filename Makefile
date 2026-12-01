SHELL := /bin/bash
.DEFAULT_GOAL := help

## ---- Run it on your laptop (free) ----
.PHONY: local local-down test
local: ## Whole app in Docker: http://localhost:8080 (kitchen password: letmecook)
	docker compose up --build

local-down: ## Stop the local app and delete its database
	docker compose down -v

test: ## API tests + both Next.js apps lint and build
	cd apps/api-tests && dotnet test
	cd apps/web-customer && npm ci && npm run lint && npm run build
	cd apps/web-kitchen && npm ci && npm run lint && npm run build

## ---- Deploy to Azure, in this order ----
.PHONY: check state infra platform configure images apps
check: ## 0. Tools installed? Which Azure subscription will be billed?
	./scripts/00-check.sh

state: ## 1. Storage for Terraform state (once)
	./scripts/01-state.sh

infra: ## 2. Terraform: AKS, ACR, PostgreSQL, Key Vault... (~20 min)
	./scripts/02-infra.sh

platform: ## 3. Envoy Gateway, Prometheus + Grafana, Argo CD (~10 min)
	./scripts/03-platform.sh

configure: ## 4. Write your Azure IDs into k8s/ and GitHub variables (then commit + push)
	./scripts/04-configure.sh

images: ## 5. Build and push the first images to ACR (~8 min)
	./scripts/05-images.sh

apps: ## 6. Hand stage and prod to Argo CD
	./scripts/06-apps.sh

## ---- Day to day ----
.PHONY: urls promote stop start
urls: ## Site URLs and the passwords for the kitchen, Argo CD and Grafana
	./scripts/urls.sh

promote: ## Open a PR that copies stage's images to prod
	gh workflow run promote.yml --repo iyanu27/dine-with-me

stop: ## Pause the cluster and database overnight (saves most of the cost)
	az aks stop -g rg-dine -n aks-dine
	az postgres flexible-server stop -g rg-dine -n $$(az postgres flexible-server list -g rg-dine --query "[0].name" -o tsv)

start: ## Resume after 'make stop'
	az postgres flexible-server start -g rg-dine -n $$(az postgres flexible-server list -g rg-dine --query "[0].name" -o tsv)
	az aks start -g rg-dine -n aks-dine

## ---- Clean up ----
.PHONY: destroy
destroy: ## Delete everything in Azure (keeps the small Terraform state storage)
	./scripts/destroy.sh

.PHONY: help
help:
	@awk 'BEGIN {FS = ":.*##"} /^## ----/ {printf "\n\033[1m%s\033[0m\n", substr($$0, 4)} /^[a-z-]+:.*##/ {printf "  \033[36m%-12s\033[0m %s\n", $$1, $$2}' $(MAKEFILE_LIST)
