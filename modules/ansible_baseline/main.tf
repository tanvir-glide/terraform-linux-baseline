locals {
  ansible_dir = "${path.module}/../../ansible"
  files       = [for f in fileset(local.ansible_dir, "**") : f if !startswith(f, ".git")]
}

resource "terraform_data" "run" {
  triggers_replace = [
    var.target_id,
    sha1(join("", [for f in sort(local.files) : filesha1("${local.ansible_dir}/${f}")])),
  ]

  provisioner "local-exec" {
    working_dir = local.ansible_dir
    environment = var.environment
    # bash -euo pipefail so a failed pre_command (e.g. wait_for_connection)
    # aborts instead of the playbook running on and masking the real error.
    # local-exec defaults to /bin/sh with no set -e.
    interpreter = ["/bin/bash", "-euo", "pipefail", "-c"]
    command     = <<-EOT
      ${var.pre_command}
      # tailscale and lynis are skipped: this baseline runs on hosts managed
      # elsewhere (tailscale joins the network out of band; lynis audit
      # reports are reviewed separately).
      ansible-playbook -i "${var.inventory}," ${join(" ", var.connection_args)} \
        --skip-tags tailscale,lynis playbook.yml
    EOT
  }
}
