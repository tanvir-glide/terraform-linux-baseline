variable "vm_name" {
  description = "Name of the VM and its disks."
  type        = string
  default     = "test_server"
}

variable "pool" {
  description = "Name of the libvirt storage pool for the VM disks."
  type        = string
  default     = "default"
}

variable "base_image" {
  description = "File name of the cloud image in this module's directory, used as the base volume."
  type        = string
  default     = "noble-server-cloudimg-amd64.img"
}

variable "memory_mb" {
  description = "Memory of the VM in megabytes."
  type        = number
  default     = 2048

  validation {
    condition     = var.memory_mb >= 1024
    error_message = "Set memory_mb to 1024 or higher!"
  }
}

variable "vcpu" {
  description = "Number of virtual CPUs for the VM."
  type        = number
  default     = 2
}

variable "disk_bytes" {
  description = "Size of the VM root disk in bytes."
  type        = number
  default     = 8 * 1024 * 1024 * 1024

  validation {
    condition     = var.disk_bytes >= 5 * 1024 * 1024 * 1024
    error_message = "Set disk_bytes to at least 5 GiB."
  }
}

variable "ssh_key_path" {
  description = "Path to the SSH private key; the .pub file of the same name is injected via cloud-init."
  type        = string
  default     = "~/.ssh/libvirt_test"
}

variable "ssh_user" {
  description = "User the playbook connects as; created by cloud-init with the public key."
  type        = string
  default     = "ubuntu"
}
