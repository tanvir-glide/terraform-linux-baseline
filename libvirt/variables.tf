variable "vm_name" {
  type    = string
  default = "test_server"
}

variable "pool" {
  type    = string
  default = "default"
}

variable "base_image" {
  type    = string
  default = "noble-server-cloudimg-amd64.img"
}

variable "memory_mb" {
  type    = number
  default = 2048

  validation {
    condition     = var.memory_mb >= 1024
    error_message = "Set memory_mb to 1024 or higher!"
  }
}

variable "vcpu" {
  type    = number
  default = 2
}

variable "disk_bytes" {
  type    = number
  default = 8 * 1024 * 1024 * 1024

  validation {
    condition     = var.disk_bytes >= 5 * 1024 * 1024 * 1024
    error_message = "Set disk_bytes to at least 5 GiB."
  }
}

variable "ssh_key_path" {
  type    = string
  default = "~/.ssh/libvirt_test"
}
