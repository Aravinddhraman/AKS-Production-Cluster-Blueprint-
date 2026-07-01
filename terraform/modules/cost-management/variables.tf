variable "name_prefix" {
  description = "Shared prefix for cost management resources."
  type        = string
}

variable "subscription_id" {
  description = "Azure subscription ID."
  type        = string
}

variable "storage_account_id" {
  description = "Storage account ID for cost analysis export."
  type        = string
  default     = ""
}

variable "resource_group_ids" {
  description = "Map of resource group names to their IDs for budget scoping."
  type        = map(string)
  default     = {}
}

variable "monthly_budget" {
  description = "Default monthly budget amount in USD."
  type        = number
  default     = 10000
}

variable "resource_group_budgets" {
  description = "Map of resource group names to their budget amounts."
  type        = map(number)
  default     = {}
}

variable "notification_emails" {
  description = "Email addresses for budget alert notifications."
  type        = list(string)
  default     = []
}

variable "tags" {
  description = "Common tags."
  type        = map(string)
  default     = {}
}
