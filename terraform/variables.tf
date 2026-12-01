variable "subscription_id" {
  type        = string
  description = "Your personal Azure subscription ID (az account show --query id -o tsv)"
}
variable "project" {
  type    = string
  default = "dine"
}
variable "location" {
  type    = string
  default = "westeurope"
}
variable "github_repo" {
  type        = string
  description = "owner/repo, e.g. iyanu27/dine-with-me"
}
variable "aks_admin_ip" {
  type        = string
  description = "Your public IP in CIDR form (curl -s ifconfig.me)/32. Only this IP can reach the AKS API."
}
