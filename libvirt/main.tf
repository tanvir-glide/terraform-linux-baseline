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
}

resource "terraform_data" "run_ansible_baseline" {
  triggers_replace = [
    libvirt_domain.vm.id,
    sha1(join("", [
      for f in concat(["playbook.yml"], tolist(fileset("${path.module}/../ansible", "roles/**/*"))) :
      filesha1("${path.module}/../ansible/${f}")
    ])),
  ]

  provisioner "local-exec" {
    working_dir = "${path.module}/../ansible"
    environment = {
      # shortcut: host key check is off, fine for a throwaway VM, use known_hosts for a real server
      ANSIBLE_HOST_KEY_CHECKING = "False"
      VM_IP                     = libvirt_domain.vm.network_interface[0].addresses[0]
      KEY                       = pathexpand(var.ssh_key_path)
    }
    command = <<-EOT
      PORT=22
      nc -z -w2 "$VM_IP" 2222 && PORT=2222
      ansible -i "$VM_IP," all -u ubuntu --private-key "$KEY" \
        -e ansible_port=$PORT -m wait_for_connection -a timeout=180
      ansible-playbook -i "$VM_IP," -u ubuntu --private-key "$KEY" \
        -e ansible_port=$PORT --skip-tags tailscale,lynis playbook.yml
    EOT
  }
}

output "vm_ip" {
  value = length(libvirt_domain.vm.network_interface[0].addresses) > 0 ? libvirt_domain.vm.network_interface[0].addresses[0] : "unknown"
}
