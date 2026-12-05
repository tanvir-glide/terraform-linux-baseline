terraform {
  required_version = ">= 1.4"
  required_providers {
    docker = {
      source  = "kreuzwerker/docker"
      version = "~> 3.0.2"
    }
  }
}

provider "docker" {
  host = var.podman_socket
}

resource "docker_image" "ubuntu_systemd" {
  name         = "docker.io/geerlingguy/docker-ubuntu2204-ansible@sha256:a1adbf8f7e960647a11efb9da79799c2c1aa47daab219a63085d117fbc0dc8fd"
  keep_locally = true
}

resource "docker_container" "test_server" {
  name       = var.container_name
  image      = docker_image.ubuntu_systemd.image_id
  privileged = true # systemd needs it in a container, test use only
  command    = ["/lib/systemd/systemd"]

  # systemd stops at once in a rootless container without these two settings
  cgroupns_mode = "host"

  volumes {
    host_path      = "/sys/fs/cgroup"
    container_path = "/sys/fs/cgroup"
  }

  # Podman fills in these values. Without this block, every plan replaces the container.
  lifecycle {
    ignore_changes = [network_mode, pid_mode, ulimit]
  }
}

module "baseline" {
  source          = "../modules/ansible_baseline"
  target_id       = docker_container.test_server.id
  inventory       = var.container_name
  connection_args = ["-c", "containers.podman.podman"]
  pre_command     = "podman exec ${var.container_name} systemctl is-system-running --wait || true"
}
