variable "container_name" {
  description = "Name of the podman container that the baseline runs against."
  type        = string
  default     = "test_server"
}

variable "podman_socket" {
  description = "Podman socket the docker provider talks to."
  type        = string
  default     = "unix:///run/user/1000/podman/podman.sock"
}
