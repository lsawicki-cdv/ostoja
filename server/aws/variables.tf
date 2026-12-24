variable "domain" {
  description = "The server's domain name, without scheme or port."
  type        = string

  validation {
    condition     = can(regex("^([A-Za-z0-9]([A-Za-z0-9-]*[A-Za-z0-9])?\\.)+[A-Za-z][A-Za-z0-9-]*[A-Za-z0-9]$", var.domain))
    error_message = "domain is a host name such as supla.example.org, without scheme, port or path."
  }
}

variable "owner_email" {
  description = "Where the warnings go."
  type        = string

  validation {
    condition     = can(regex("^[^@\\s]+@[^@\\s]+$", var.owner_email))
    error_message = "owner_email is an e-mail address."
  }
}

variable "first_commit" {
  description = "The commit a server with an empty data disk starts from."
  type        = string

  validation {
    condition     = can(regex("^[0-9a-f]{40}$", var.first_commit))
    error_message = "first_commit is a full commit id: 40 hex digits in lower case."
  }
}

variable "public" {
  description = "Open TCP 80, 443 and 2016 to the internet."
  type        = bool
  default     = false
}

variable "running" {
  description = "One server, or none: for a pause or a restore."
  type        = bool
  default     = true
}

variable "spot" {
  description = "Use a spot server."
  type        = bool
  default     = false
}

variable "cost_label" {
  description = "Switch the Project cost label on."
  type        = bool
  default     = false
}

variable "data_snapshot_id" {
  description = "Snapshot for a new data disk; counts only when the disk is created."
  type        = string
  default     = null
}

variable "region" {
  type    = string
  default = "eu-north-1"
}

# Not taken from a list of zones: a changed list would try to move the data disk.
variable "availability_zone" {
  description = "Zone of the server and its data disk."
  type        = string
  default     = "eu-north-1a"
}
