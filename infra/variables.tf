variable "app_name" {
  type        = string
  description = "Application name exposed by /info"
}

variable "app_env" {
  type        = string
  description = "Deployment environment"
}

variable "log_level" {
  type        = string
  description = "Application log level"
}

variable "port" {
  type        = number
  description = "Application listening port"

  validation {
    condition     = var.port >= 1024 && var.port <= 65535
    error_message = "port must be between 1024 and 65535."
  }
}

variable "fail_mode" {
  type        = number
  description = "Readiness failure mode: 0 or 1"

  validation {
    condition     = var.fail_mode == 0 || var.fail_mode == 1
    error_message = "fail_mode must be 0 or 1."
  }
}
