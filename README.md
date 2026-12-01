# Dine With Me

A restaurant ordering platform on Azure Kubernetes Service, where **Git is the only way to deploy**.
Customers order from a menu and track their order; the kitchen moves orders through
Placed → Preparing → Ready → Collected. GitHub Actions builds and scans every change, and
Argo CD deploys it: to stage automatically, to prod through a reviewed pull request.

```text
git push ──▶ GitHub Actions: test · Trivy scan · build ──▶ image to ACR
                    │
                    └── commits the new image tag to k8s/overlays/stage
                                          │
               Argo CD (inside AKS) sees the commit ──▶ deploys stage
               "make promote" opens a PR ──▶ merge ──▶ Argo CD deploys prod
```

## What's in it

| Part | Tech | Folder |
|---|---|---|
| API | ASP.NET Core 10 minimal API, EF Core, PostgreSQL, JWT for the kitchen, Prometheus metrics | `apps/api`, tests in `apps/api-tests` |
| Customer site | Next.js 16: menu, cart, order tracking | `apps/web-customer` |
| Kitchen site | Next.js 16 at `/kitchen`: login, order board | `apps/web-kitchen` |
| Infrastructure | Terraform: AKS, ACR, PostgreSQL Flexible Server (private), Key Vault, Log Analytics, workload identity, GitHub OIDC | `terraform/` |
| Kubernetes | Kustomize base + stage/prod overlays, Gateway API routes, Key Vault secrets via CSI | `k8s/` |
| GitOps | Argo CD project + one app per environment | `argocd/` |
| CI/CD | Test, scan, build, push, update stage; promotion PR to prod | `.github/workflows/` |

## Run it locally (free)

Needs Docker. Then:

```bash
make local     # http://localhost:8080 and http://localhost:8080/kitchen (password: letmecook)
```

## Deploy to Azure (~45 min, ~$7/day while running)

Needs: Azure CLI, Terraform, kubectl, Helm, Docker, jq, GitHub CLI, and a **personal** Azure subscription.

```bash
az login
make check        # 0. tools + which subscription will be billed
make state        # 1. storage for Terraform state
make infra        # 2. Terraform creates AKS, ACR, PostgreSQL, Key Vault (~20 min)
make platform     # 3. Envoy Gateway, Prometheus + Grafana, Argo CD
make configure    # 4. your Azure IDs into k8s/ + GitHub variables
git add k8s && git commit -m "chore: configure for my Azure environment" && git push
make images       # 5. first images to ACR
make apps         # 6. Argo CD takes over stage and prod
make urls         # where everything is + passwords
```

After that you never run `kubectl apply` for the app. Push to `main` and stage updates by itself;
run `make promote` and merge the PR to update prod.

GitHub repo settings needed once: **Settings → Actions → General → Workflow permissions: Read and write**,
and tick **Allow GitHub Actions to create and approve pull requests**.

## Stop paying

```bash
make stop       # pause overnight (cluster + database)
make destroy    # delete everything
```

## Why each tool

See the build manual for the reasoning behind each choice (why AKS, why GitOps, why
workload identity, and so on), plus troubleshooting and interview notes.
