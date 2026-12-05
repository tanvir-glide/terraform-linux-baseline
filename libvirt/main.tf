terraform {
  required_version = ">= 1.4"
  required_providers {
    libvirt = {
      source  = "dmacvicar/libvirt"
      version = "~> 0.8.1"
    }
  }
}

provider "libvirt" {
  uri = "qemu:///system"
}

resource "libvirt_volume" "ubuntu_base" {
  name   = "noble-base.qcow2"
  pool   = var.pool
  source = "${path.module}/${var.base_image}"
  format = "qcow2"
}

resource "libvirt_volume" "vm_disk" {
  name           = "${var.vm_name}-root.qcow2"
  pool           = var.pool
  base_volume_id = libvirt_volume.ubuntu_base.id
  size           = var.disk_bytes
}

resource "libvirt_cloudinit_disk" "init" {
  name = "${var.vm_name}-cloudinit.iso"
  pool = var.pool
  user_data = templatefile("${path.module}/user-data.yaml.tftpl", {
    ssh_key = trimspace(file(pathexpand("${var.ssh_key_path}.pub")))
  })
}

resource "libvirt_domain" "vm" {
  name      = var.vm_name
  memory    = var.memory_mb
  vcpu      = var.vcpu
  cloudinit = libvirt_cloudinit_disk.init.id

  disk {
    volume_id = libvirt_volume.vm_disk.id
  }

  network_interface {
    network_name   = "default"
    wait_for_lease = true
  }

  console {
    type        = "pty"
    target_port = "0"
    target_type = "serial"
  }

  graphics {
    type        = "vnc"
    listen_type = "address"
  }

}

locals {
  vm_ip = libvirt_domain.vm.network_interface[0].addresses[0]
}

module "baseline" {
  source    = "../modules/ansible_baseline"
  target_id = libvirt_domain.vm.id
  inventory = local.vm_ip

  environment = {
    # shortcut: host key check is off, fine for a throwaway VM, use known_hosts for a real server
    ANSIBLE_HOST_KEY_CHECKING = "False"
    VM_IP                     = local.vm_ip
    KEY                       = pathexpand(var.ssh_key_path)
  }

  pre_command = <<-EOT
    PORT=22
    timeout 2 bash -c "exec 3<>/dev/tcp/$VM_IP/2222" 2>/dev/null && PORT=2222
    ansible -i "$VM_IP," all -u ubuntu --private-key "$KEY" \
      -e ansible_port=$PORT -m wait_for_connection -a timeout=180
  EOT

  connection_args = ["-u", "ubuntu", "--private-key", "\"$KEY\"", "-e", "ansible_port=$PORT"]
}

output "vm_ip" {
  value = local.vm_ip
}
