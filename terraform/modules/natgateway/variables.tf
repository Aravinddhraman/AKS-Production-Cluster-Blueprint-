variable "name_prefix" {
  description = "Shared prefix for all resource names."
  type        = string
}

variable "location" {
  description = "Azure region for NAT Gateway resources."
  type        = string
}

variable "resource_group_name" {
  description = "Resource group name for the NAT Gateway."
  type        = string
}

variable "public_ip_ids" {
  description = "List of Public IP address IDs to associate with the NAT Gateway."
  type        = list(string)
  default     = []
}

variable "public_ip_prefix_ids" {
  description = "Optional list of Public IP prefix IDs for additional outbound IPs."
  type        = list(string)
  default     = []
}

variable "subnet_ids" {
  description = "Subnet IDs to associate with the NAT Gateway."
  type        = list(string)
  default     = []
}

variable "idle_timeout_minutes" {
  description = "Idle timeout for the NAT Gateway in minutes."
  type        = number
  default     = 4
}

variable "zones" {
  description = "Availability zones for NAT Gateway (currently zonal only)."
  type        = list(string)
  default     = ["1", "2", "3"]
}

variable "tags" {
  description = "Common tags applied to NAT Gateway resources."
  type        = map(string)
  default     = {}
}
