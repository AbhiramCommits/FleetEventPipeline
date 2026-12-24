variable "location" {
  type    = string
  default = "eastus2"
}

variable "alert_email" {
  description = "Gets the budget alerts."
  type        = string
}

variable "client_ip" {
  description = "Public IPv4 address that may reach the database."
  type        = string

  validation {
    condition     = can(cidrnetmask("${var.client_ip}/32")) && var.client_ip != "0.0.0.0"
    error_message = "client_ip must be one IPv4 address."
  }
}

variable "budget_usd" {
  type    = number
  default = 10
}

variable "budget_start" {
  description = "First day of the current month, for example 2027-01-01T00:00:00Z."
  type        = string
}

variable "function_zip" {
  type    = string
  default = "../../build/function.zip"
}
