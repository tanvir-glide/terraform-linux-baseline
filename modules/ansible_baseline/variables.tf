variable "target_id" {
  type        = string
  description = "ID of the VM or container. A new ID runs the playbook again."
}

variable "inventory" {
  type        = string
  description = "Host name or IP address that Ansible connects to."
}

variable "connection_args" {
  type        = list(string)
  description = "Extra ansible-playbook arguments that set how to connect."
}

variable "pre_command" {
  type        = string
  default     = ""
  description = "Shell command to run before the playbook."
}

variable "environment" {
  type    = map(string)
  default = {}
}

variable "skip_tags" {
  type    = list(string)
  default = ["tailscale", "lynis"]
}
