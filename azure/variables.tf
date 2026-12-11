variable "subscription_id" {
  description = "Azure subscription ID. Run `az login` first; find it with `az account show --query id`."
  type        = string
}

variable "vm_name" {
  description = "Name of the VM and its Azure resources."
  type        = string
  default     = "test_server"
}

variable "location" {
  description = "Azure region for all resources."
  type        = string
  default     = "westeurope"
}

variable "vm_size" {
  description = "Azure VM size. Raise to Standard_B2s if the apt upgrade runs out of memory."
  type        = string
  default     = "Standard_B1s"
}

variable "ssh_key_path" {
  description = "Path to the SSH private key; the .pub file of the same name is injected into the VM."
  type        = string
  default     = "~/.ssh/libvirt_test"
}

variable "ssh_user" {
  description = "Admin user Azure creates on the VM; the playbook connects as this user."
  type        = string
  default     = "azureuser"
}

variable "baseline_ssh_port" {
  description = "SSH port after hardening. Must match linux_baseline_ssh_port in the ansible submodule, or the NSG blocks every re-run."
  type        = string
  default     = "2222"
}
