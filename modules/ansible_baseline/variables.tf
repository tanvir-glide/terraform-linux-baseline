variable "target_id" {
  type        = string
  description = "ID of the VM or container. A new ID runs the playbook again."
}

variable "inventory" {
  type        = string
  description = "Host name or IP address that Ansible connects to."
}

variable "connection" {
  description = "How ansible-playbook connects to the target. All fields optional; unset fields are omitted from the command."
  type = object({
    user        = optional(string, null)
    private_key = optional(string, null)
    type        = optional(string, null)
  })
  default = {}
}

variable "environment" {
  description = "Extra environment variables for the ansible-playbook run, e.g. ANSIBLE_HOST_KEY_CHECKING."
  type        = map(string)
  default     = {}
}
