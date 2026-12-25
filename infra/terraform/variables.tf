variable "location" {
  description = "Student subscriptions allow few regions, and not all of those allow PostgreSQL."
  type        = string
  default     = "westus3"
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

variable "db_sku" {
  description = "Regions can refuse the small size to a student subscription. GP_Standard_D2ds_v5 is the next one, about 18 cents an hour."
  type        = string
  default     = "B_Standard_B1ms"
}

variable "budget_usd" {
  type    = number
  default = 10
}

variable "budget_start" {
  description = "First day of the current month, for example 2027-01-01T00:00:00Z."
  type        = string
}

variable "subscribe" {
  description = "Connect the topic to the Function. Needs the Function's code in place."
  type        = bool
  default     = true
}
