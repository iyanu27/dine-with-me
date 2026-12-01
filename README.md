# 🍽️ Dine With Me: GitOps Restaurant Ordering Platform on AKS

An end-to-end **DevOps and platform engineering project**: a restaurant ordering application
delivered to **Azure Kubernetes Service** with **Terraform**, **GitHub Actions** and **Argo CD**,
where **Git is the only way to deploy**.

![Customer site](docs/images/customer-site.png)

---

## 🚀 Why this project exists

This project was built to practise how a real team ships software on Azure:

- 🏗️ Provision cloud infrastructure **entirely from code** (Terraform)
- 🔄 Separate **CI** (build, test, scan) from **CD** (deploy), and connect them through Git
- ☸️ Run several services and two environments on one **Kubernetes platform**
- 🔐 Run with **no passwords between services**: identities instead of secrets
- 📊 Make the app **observable**: business and technical metrics in Grafana

> ⚠️ This is a personal learning and portfolio project, not a commercial product.

---

## 🧠 What this repository shows

| Capability | How it's done here |
|---|---|
| Infrastructure as Code | Every Azure resource is created by Terraform with remote state, and destroyed with one command |
| GitOps continuous delivery | Argo CD runs inside AKS and syncs the cluster to Git; CI never touches the cluster |
| Environment promotion | `stage` updates on every push to `main`; `prod` updates only when a promotion pull request is merged |
| Passwordless security | Workload identity (pods → Key Vault), managed identity (AKS → ACR), OIDC (GitHub → Azure) |
| Supply-chain checks | Tests, Terraform and manifest validation, and a Trivy vulnerability scan before any image is pushed |
| Self-healing | Manual changes to the cluster are reverted by Argo CD within seconds |
| Observability | Prometheus metrics from the API (orders, errors, latency), Grafana dashboards, Azure Log Analytics |

---

## 🧱 Platform overview

### Application layer

| Service | Tech | Purpose |
|---|---|---|
| **API** | ASP.NET Core 10 (minimal API), EF Core, PostgreSQL | Menu, orders, kitchen workflow (Placed → Preparing → Ready → Collected), JWT login for the kitchen |
| **Customer site** | Next.js 16 | Browse the menu, place an order, watch its status live |
| **Kitchen site** | Next.js 16, served at `/kitchen` | Staff log in and move orders through the kitchen |

### Platform and DevOps layer

| Layer | Tools |
|---|---|
| Cloud | Microsoft Azure |
| Infrastructure as Code | Terraform (AzureRM v5) |
| Containers | Docker (multi-stage, non-root images) |
| Registry | Azure Container Registry (ACR) |
| Orchestration | Azure Kubernetes Service (AKS) |
| Manifests | Kustomize (base + stage/prod overlays) |
| Traffic | Envoy Gateway (Kubernetes Gateway API) |
| Continuous integration | GitHub Actions |
| Continuous delivery | Argo CD (GitOps) |
| Secrets | Azure Key Vault + Secrets Store CSI driver + workload identity |
| Database | Azure Database for PostgreSQL Flexible Server (private) |
| Security scanning | Trivy |
| Monitoring | Prometheus + Grafana (kube-prometheus-stack), Azure Log Analytics |

---

## 🖼️ Architecture

```mermaid
flowchart TB
    dev(["👩🏾‍💻 Developer"]) -->|git push| repo
    users(["🧑🏽‍🍳 Customers & kitchen staff"]) -->|HTTP| gw

    subgraph github["GitHub"]
        repo["Repository<br/>apps · k8s · terraform · argocd"]
        ci["GitHub Actions<br/>test · scan · build"]
        repo -->|on push| ci
        ci -->|commits new image tag| repo
    end

    subgraph azure["Azure (created by Terraform)"]
        acr[("Container Registry<br/>images tagged by commit SHA")]
        kv[("Key Vault<br/>DB strings · JWT key · kitchen password")]
        pg[("PostgreSQL Flexible Server<br/>private · dine_stage · dine_prod")]
        logs[("Log Analytics<br/>node & pod logs")]

        subgraph aks["AKS cluster"]
            argo["Argo CD<br/>syncs Git → cluster"]
            gw["Envoy Gateway<br/>one public IP"]
            subgraph stage["namespace: dine-stage"]
                s["api · customer · kitchen"]
            end
            subgraph prod["namespace: dine-prod"]
                p["api · customer · kitchen"]
            end
            mon["Prometheus + Grafana"]
        end
    end

    ci -->|push image via OIDC| acr
    repo -.->|pulls desired state| argo
    argo --> stage
    argo --> prod
    gw --> stage
    gw --> prod
    acr -.->|pull with managed identity| aks
    stage & prod -.->|secrets via workload identity| kv
    stage & prod -->|private network| pg
    mon -.->|scrapes /metrics| stage & prod
    aks -.-> logs
```

### Delivery flow

```mermaid
sequenceDiagram
    autonumber
    actor Dev as Developer
    participant GH as GitHub repo
    participant CI as GitHub Actions
    participant ACR as Azure Container Registry
    participant Argo as Argo CD (in AKS)
    participant AKS as AKS

    Dev->>GH: push to main
    GH->>CI: trigger CI
    CI->>CI: dotnet test · lint · build · terraform validate · kubeconform
    CI->>CI: docker build + Trivy scan (fail on HIGH/CRITICAL)
    CI->>ACR: push image :<commit-sha> (OIDC login, no secret)
    CI->>GH: commit new tag to k8s/overlays/stage
    Argo->>GH: notices the commit
    Argo->>AKS: sync dine-stage
    Dev->>CI: run "Promote stage to prod"
    CI->>GH: open PR copying stage tags to k8s/overlays/prod
    Dev->>GH: review + merge PR
    Argo->>AKS: sync dine-prod
```

---

## 🧰 Why each tool

| Tool | Its job here | Why this one |
|---|---|---|
| **Terraform** | Create every Azure resource | Repeatable, reviewable, destroyable; state is stored remotely and locked |
| **AKS** | Run the containers | Azure runs the control plane for free (Free tier); built-in workload identity, Key Vault CSI, ACR integration and Container Insights |
| **ACR** | Store images next to the cluster | AKS pulls with its managed identity, so no registry password exists |
| **PostgreSQL Flexible Server** | Store menu and orders | Azure handles backups and patching; private network only |
| **Key Vault + CSI driver** | Keep secrets out of Git and manifests | Secrets are generated by Terraform and mounted into pods as files at runtime |
| **Workload identity** | Let pods prove who they are to Azure | Kubernetes service accounts are trusted by an Azure identity; no client secrets |
| **Kustomize** | One set of manifests, small per-environment changes | Stage and prod differ only in namespace, hostname, image tags and database |
| **Envoy Gateway** | Route internet traffic | Standard Gateway API (the successor to Ingress); one load balancer for every app and environment |
| **GitHub Actions** | Continuous integration | Lives next to the code; logs into Azure with OIDC, so there are no stored credentials |
| **Trivy** | Vulnerability scanning | Blocks images with fixable HIGH/CRITICAL CVEs before they reach the registry |
| **Argo CD** | Continuous delivery (GitOps) | Pull-based, so CI needs no cluster access; detects and reverts drift; every deployment is a Git commit |
| **Prometheus + Grafana** | App metrics and dashboards | Standard Kubernetes monitoring; the API exposes orders, request rate, errors and latency |
| **Log Analytics** | Cluster logs and health | Built into AKS with one Terraform block, searchable with KQL |

---

## 📂 Repository structure

```text
dine-with-me/
├── apps/
│   ├── api/                  # ASP.NET Core 10 API + EF Core migrations + Dockerfile
│   ├── api-tests/            # xUnit tests (order rules, auth, probes)
│   ├── web-customer/         # Next.js customer site
│   └── web-kitchen/          # Next.js kitchen board (basePath /kitchen)
├── terraform/                # AKS, ACR, PostgreSQL, Key Vault, identities, Log Analytics
├── k8s/
│   ├── base/                 # Deployments, Services, HTTPRoute, SecretProviderClass, ServiceMonitor
│   ├── overlays/stage/       # stage namespace, hostname, image tags
│   ├── overlays/prod/        # prod namespace, hostname, image tags, prod database
│   └── platform/             # shared Gateway
├── argocd/                   # Argo CD project + one Application per environment
├── .github/workflows/
│   ├── ci.yml                # test → validate → build + scan + push → update stage
│   └── promote.yml           # opens a PR promoting stage images to prod
├── scripts/                  # optional helpers that automate the steps below
├── docker-compose.yml        # run everything locally
└── Caddyfile                 # local gateway (plays Envoy Gateway's role)
```

---

## 🌿 Environments and GitOps model

| Environment | Namespace | Deployed when | URL |
|---|---|---|---|
| **stage** | `dine-stage` | Every push to `main` (CI commits the new image tag) | `http://stage.<gateway-ip>.nip.io` |
| **prod** | `dine-prod` | A promotion pull request is merged | `http://<gateway-ip>.nip.io` |

- Git holds the **desired state**; Argo CD makes the cluster match it.
- CI only **writes image tags into Git**; it never runs `kubectl` and has no cluster credentials.
- Prod runs the **exact images tested in stage**, not a rebuild.
- **Rollback** = revert the commit; Argo CD restores the previous version.
- Both environments share one cluster to halve the cost. In a real company prod would get its own cluster and subscription.

---

## 🔐 Security model

| From → To | How it authenticates |
|---|---|
| GitHub Actions → Azure | OIDC federated credential, trusted only for `main` of this repo; role: `AcrPush` on one registry |
| AKS → ACR | Kubelet managed identity with `AcrPull` |
| API pods → Key Vault | Workload identity for service account `api` in `dine-stage` / `dine-prod`; role: `Key Vault Secrets User` (read-only) |
| API pods → PostgreSQL | Private network only (no public endpoint); credentials from Key Vault |
| You → AKS API | Restricted to your IP (`authorized_ip_ranges`) |

Containers run as non-root with a read-only root filesystem, and all capabilities dropped.

---

## 🧪 Run it locally

Needs Docker.

```bash
git clone git@github.com:iyanu27/dine-with-me.git
cd dine-with-me
docker compose up --build
```

- Customer site: http://localhost:8080
- Kitchen site: http://localhost:8080/kitchen (password `letmecook`)

Run the tests (needs the .NET 10 SDK and Node 24):

```bash
dotnet test apps/api-tests
cd apps/web-customer && npm ci && npm run lint && npm run build
```

---

## ☁️ Deploy it to Azure yourself

Costs about **$7/day** while running (two `Standard_D2s_v5` nodes are most of it). Use a **personal** subscription.

**Tools:** Azure CLI, Terraform ≥ 1.9, kubectl, Helm, Docker with buildx, GitHub CLI (optional).

### 1. Sign in and pick the subscription

```bash
az login
az account set --subscription "<your subscription>"
az account show -o table
```

### 2. Create storage for Terraform state (once)

Terraform needs somewhere to keep its state file before it can create anything else.

```bash
az group create -n rg-dine-tfstate -l westeurope
az storage account create -n <unique-name> -g rg-dine-tfstate -l westeurope --sku Standard_LRS --min-tls-version TLS1_2
az storage container create -n tfstate --account-name <unique-name>
```

Create `terraform/backend.hcl` (git-ignored):

```hcl
resource_group_name  = "rg-dine-tfstate"
storage_account_name = "<unique-name>"
container_name       = "tfstate"
key                  = "dine.tfstate"
```

### 3. Create the infrastructure

Create `terraform/terraform.tfvars` (git-ignored) from `terraform/terraform.tfvars.example`:

```hcl
subscription_id = "<az account show --query id -o tsv>"
github_repo     = "<your-github-user>/dine-with-me"
aks_admin_ip    = "<curl -s ifconfig.me>/32"
```

```bash
cd terraform
terraform init -backend-config=backend.hcl
terraform plan -out tfplan
terraform apply tfplan                       # ~20 minutes
az aks get-credentials -g rg-dine -n aks-dine
kubectl get nodes
```

### 4. Install the platform add-ons

```bash
helm install eg oci://docker.io/envoyproxy/gateway-helm --version 1.10.0 \
  -n envoy-gateway-system --create-namespace --wait
kubectl apply -f k8s/platform/gateway.yaml

helm repo add prometheus-community https://prometheus-community.github.io/helm-charts
helm repo add argo https://argoproj.github.io/argo-helm
helm install monitoring prometheus-community/kube-prometheus-stack --version 94.3.0 \
  -n monitoring --create-namespace --wait \
  --set alertmanager.enabled=false \
  --set prometheus.prometheusSpec.serviceMonitorSelectorNilUsesHelmValues=false
helm install argocd argo/argo-cd --version 10.20.2 -n argocd --create-namespace --wait

kubectl get gateway public -n gateway        # note the ADDRESS (your gateway IP)
```

### 5. Point the manifests at your Azure resources

Get your values:

```bash
terraform -chdir=terraform output
```

Edit by hand. None of these are secrets:

| File | Replace | With |
|---|---|---|
| `k8s/base/api.yaml` | `API_IDENTITY_CLIENT_ID` (2×) | `api_identity_client_id` |
| `k8s/base/api.yaml` | `KEY_VAULT_NAME` | `key_vault_name` |
| `k8s/base/api.yaml` | `AZURE_TENANT_ID` | `tenant_id` |
| `k8s/overlays/*/kustomization.yaml` | `ACR_LOGIN_SERVER` | `acr_login_server` |
| `k8s/overlays/*/kustomization.yaml` | `GATEWAY_IP` | the gateway address from step 4 |

Commit and push. Argo CD deploys what is in GitHub, not what is on your laptop.

### 6. Connect GitHub Actions to Azure

In GitHub → **Settings → Secrets and variables → Actions → Variables**, add:
- `AZURE_CLIENT_ID` (`github_client_id`)
- `AZURE_TENANT_ID`
- `AZURE_SUBSCRIPTION_ID`
- `ACR_NAME`
- `ACR_LOGIN_SERVER`

In **Settings → Actions → General**:
- Set **Workflow permissions** to *Read and write*.
- Tick **Allow GitHub Actions to create and approve pull requests**.

### 7. Push the first images

```bash
ACR=$(terraform -chdir=terraform output -raw acr_login_server)
az acr login -n $(terraform -chdir=terraform output -raw acr_name)
docker buildx build --platform linux/amd64 -t $ACR/dine-api:v0.1.0      --push apps/api
docker buildx build --platform linux/amd64 -t $ACR/dine-customer:v0.1.0 --push apps/web-customer
docker buildx build --platform linux/amd64 -t $ACR/dine-kitchen:v0.1.0  --push apps/web-kitchen
```

`--platform linux/amd64` matters on Apple silicon: AKS nodes are amd64.

### 8. Hand the environments to Argo CD

```bash
kubectl apply -f argocd/
```

Watch it in the Argo CD UI:

```bash
kubectl port-forward svc/argocd-server -n argocd 8443:443
kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' | base64 -d
# https://localhost:8443 → user: admin
```

Open `http://stage.<gateway-ip>.nip.io` and `http://<gateway-ip>.nip.io`. Get the kitchen password from Key Vault:

```bash
az keyvault secret show --vault-name <key_vault_name> -n kitchen-password --query value -o tsv
```

### 9. Ship a change

1. Change something in `apps/` and push to `main`. CI tests, scans and builds it, then commits the new tag. Argo CD updates **stage**.
2. GitHub → **Actions → Promote stage to prod → Run workflow**. Review and merge the PR. Argo CD updates **prod**.
3. Try drift: `kubectl scale deploy/api -n dine-stage --replicas=5`. Argo CD puts it back to 2.

> The `scripts/` folder and `Makefile` automate these same steps (`make help`) if you prefer.

---

## 📊 Observability

```bash
kubectl port-forward svc/monitoring-grafana -n monitoring 3000:80
kubectl get secret monitoring-grafana -n monitoring -o jsonpath='{.data.admin-password}' | base64 -d
```

| Panel | PromQL |
|---|---|
| Orders per minute | `sum by (namespace) (rate(dine_orders_placed_total[5m])) * 60` |
| Requests by status | `sum by (namespace, code) (rate(http_requests_received_total{job="api"}[5m]))` |
| p95 latency | `histogram_quantile(0.95, sum by (le, namespace) (rate(http_request_duration_seconds_bucket{job="api"}[5m])))` |
| Kitchen activity | `sum by (status) (increase(dine_order_status_changes_total[1h]))` |

Cluster logs and node health: Azure Portal → `aks-dine` → **Insights** / **Logs**.

---

## 💰 Cost and teardown

| Item | Approx. per day |
|---|---|
| AKS control plane (Free tier) | $0 |
| 2 × Standard_D2s_v5 nodes | ~$4.60 |
| Load balancer + public IP | ~$0.70 |
| PostgreSQL B1ms | ~$0.60 |
| ACR Basic, Key Vault, Log Analytics | ~$0.70 |

Pause overnight:

```bash
az aks stop -g rg-dine -n aks-dine
```

Delete everything:

```bash
terraform -chdir=terraform destroy
```

---

## 🧠 Design principles

- **Git is the control plane.** What runs is what's in Git; every change has an author and a history.
- **No secrets in code or CI.** Identities everywhere; the only password lives in Key Vault.
- **Build once, deploy many.** The image tested in stage is the image that runs in prod.
- **Separation of concerns.** Terraform owns Azure, Argo CD owns the cluster's apps, CI owns building and scanning.
- **Clarity over cleverness.** One flat Terraform folder, two overlays, two workflows.

### Known limitations and next steps

- HTTP only: add HTTPS with a real domain and cert-manager
- Stage and prod share a cluster: split them for real isolation
- Single shared kitchen password: add proper user accounts
- Terraform in one folder: split into reusable modules
- Progressive delivery (canary with Argo Rollouts) is shown in [order-management-platform](https://github.com/iyanu27/order-management-platform)

---

## 👤 Author

**Iyanu Solomon**, DevOps Engineer · [github.com/iyanu27](https://github.com/iyanu27)
