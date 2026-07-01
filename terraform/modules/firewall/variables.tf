variable "name_prefix" {
  description = "Shared prefix for all resource names."
  type        = string
}

variable "location" {
  description = "Azure region for Firewall resources."
  type        = string
}

variable "resource_group_name" {
  description = "Resource group name where the Firewall will be deployed."
  type        = string
}

variable "subnet_id" {
  description = "Subnet ID for the Firewall (AzureFirewallSubnet)."
  type        = string
}

variable "public_ip_address_id" {
  description = "Public IP address ID for the Firewall."
  type        = string
}

variable "tier" {
  description = "Firewall SKU tier: Standard or Premium."
  type        = string
  default     = "Standard"
}

variable "zones" {
  description = "Availability zones for the Firewall."
  type        = list(string)
  default     = ["1", "2", "3"]
}

variable "tags" {
  description = "Common tags applied to all Firewall resources."
  type        = map(string)
  default     = {}
}

variable "dns_servers" {
  description = "Optional DNS servers for the firewall policy."
  type        = list(string)
  default     = []
}

variable "trusted_fqdns" {
  description = "Allowlist FQDNs for threat intelligence."
  type        = list(string)
  default     = []
}

variable "trusted_ips" {
  description = "Allowlist IP addresses for threat intelligence."
  type        = list(string)
  default     = []
}

variable "private_ip_ranges" {
  description = "SNAT private IP ranges through the firewall."
  type        = list(string)
  default     = ["10.0.0.0/8", "172.16.0.0/12", "192.168.0.0/16"]
}

variable "aks_subnet_addresses" {
  description = "AKS node pool subnet CIDR for firewall source rules."
  type        = list(string)
  default     = ["10.0.1.0/24"]
}

variable "allowed_fqdns" {
  description = "FQDNs allowed through the firewall application rules."
  type        = list(string)
  default     = []
}

variable "acr_fqdns" {
  description = "ACR registry FQDNs to allow through the firewall."
  type        = list(string)
  default     = []
}
