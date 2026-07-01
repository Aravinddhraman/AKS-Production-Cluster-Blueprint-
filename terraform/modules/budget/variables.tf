variable "name_prefix" {
  description = "Shared prefix for budget names."
  type        = string
}

variable "amount" {
  description = "Monthly budget amount in USD for resource group budgets."
  type        = number
  default     = 5000
}

variable "subscription_amount" {
  description = "Monthly budget amount in USD for subscription-level budget."
  type        = number
  default     = 20000
}

variable "resource_group_names" {
  description = "List of resource group names to attach budgets to."
  type        = list(string)
  default     = []
}

variable "subscription_id" {
  description = "Subscription ID for subscription-level budget."
  type        = string
  default     = ""
}

variable "notification_emails" {
  description = "Email addresses to notify on budget thresholds."
  type        = list(string)
  default     = []
}

variable "tags" {
  description = "Common tags."
  type        = map(string)
  default     = {}
}
