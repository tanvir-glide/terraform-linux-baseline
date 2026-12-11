locals {
  ansible_dir = "${path.module}/../../ansible"

  # Files the run consumes. Only these are hashed into the trigger, so a
  # docs or molecule change does not re-provision the VM, and VCS metadata
  # needs no special case.
  files = setunion(
    fileset(local.ansible_dir, "playbook.yml"),
    fileset(local.ansible_dir, "ansible.cfg"),
    fileset(local.ansible_dir, "requirements.yml"),
    fileset(local.ansible_dir, "group_vars/**"),
    fileset(local.ansible_dir, "host_vars/**"),
    fileset(local.ansible_dir, "roles/**"),
  )

  connection_args = concat(
    var.connection.user != null ? ["-u", var.connection.user] : [],
    var.connection.private_key != null ? ["--private-key", var.connection.private_key] : [],
    var.connection.type != null ? ["-c", var.connection.type] : [],
  )
}

resource "terraform_data" "run" {
  triggers_replace = [
    var.target_id,
    # A changed connection or environment must run the playbook again, or the
    # plan would show no change and the new config would silently do nothing.
    sha1(jsonencode([var.connection, var.environment])),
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
