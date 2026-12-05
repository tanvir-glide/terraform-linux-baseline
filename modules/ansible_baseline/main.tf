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
    command     = <<-EOT
      ${var.pre_command}
      ansible-playbook -i "${var.inventory}," ${join(" ", var.connection_args)} \
        --skip-tags ${join(",", var.skip_tags)} playbook.yml
    EOT
  }
}
