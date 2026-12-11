locals {
  ansible_dir = "${path.module}/../../ansible"
  # Everything except the VCS metadata itself: the playbook and roles change
  # the VM, .github/.gitignore do not, so they must not trigger a re-run.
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

  lifecycle {
    precondition {
      # Without this, an uninitialized submodule makes fileset return an empty
      # set, the hash stays constant, and the failure only appears at apply.
      condition     = fileexists("${local.ansible_dir}/playbook.yml")
      error_message = "The ansible submodule is not initialized. Run: git submodule update --init"
    }
  }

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
