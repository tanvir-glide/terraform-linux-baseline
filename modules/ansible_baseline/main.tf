locals {
  ansible_dir = "${path.module}/../../ansible"
  files       = [for f in fileset(local.ansible_dir, "**") : f if !startswith(f, ".git")]

  connection_args = concat(
    var.connection.user != null ? ["-u", var.connection.user] : [],
    var.connection.private_key != null ? ["--private-key", var.connection.private_key] : [],
    var.connection.type != null ? ["-c", var.connection.type] : [],
  )
}

resource "terraform_data" "run" {
  triggers_replace = [
    var.target_id,
    sha1(join("", [for f in sort(local.files) : filesha1("${local.ansible_dir}/${f}")])),
  ]

  provisioner "local-exec" {
    working_dir = local.ansible_dir
    environment = var.environment
    # tailscale and lynis are skipped: this baseline runs on hosts managed
    # elsewhere (tailscale joins the network out of band; lynis audit
    # reports are reviewed separately).
    # Readiness (SSH port discovery, wait_for_connection, systemd settle)
    # lives in the playbook's first play, not here.
    command = "ansible-playbook -i \"${var.inventory},\" ${join(" ", local.connection_args)} --skip-tags tailscale,lynis playbook.yml"
  }
}
