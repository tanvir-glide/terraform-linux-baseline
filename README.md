# terraform-linux-baseline

[![Terraform CI](https://github.com/tanvir-glide/terraform-linux-baseline/actions/workflows/terraform.yml/badge.svg)](https://github.com/tanvir-glide/terraform-linux-baseline/actions/workflows/terraform.yml)
![Terraform](https://img.shields.io/badge/Terraform-1.4%2B-7B42BC?style=flat-square&logo=terraform&logoColor=white)
![Libvirt](https://img.shields.io/badge/Libvirt%2FKVM-Ubuntu%2024.04-E95420?style=flat-square&logo=linux&logoColor=white)
![Podman](https://img.shields.io/badge/Podman-Ubuntu%2022.04%20%7C%20Rootless-892CA0?style=flat-square&logo=podman&logoColor=white)
![Azure](https://img.shields.io/badge/Azure-Ubuntu%2024.04-0089D6?style=flat-square&logo=microsoftazure&logoColor=white)
![License](https://img.shields.io/badge/License-GPLv3-blue?style=flat-square)

Three Terraform targets that create a test server and then run the
[ansible-linux-baseline](https://github.com/tanvir-glide/ansible-linux-baseline)
playbook against it:

- **`libvirt/`** - an Ubuntu 24.04 cloud image booted as a KVM VM via
  cloud-init, then hardened over SSH. This is the "authentic" target: a real
  machine with a real SSH port change
- **`podman/`** - an Ubuntu 22.04 container with systemd, using rootless
  Podman
- **`azure/`** - an Ubuntu 24.04 VM in Azure, hardened over its public IP

All targets share the same `ansible/` submodule, so the hardening logic lives
in one place. All targets also call the same Terraform module,
`modules/ansible_baseline/`, to run the playbook.

## Table of Contents

- [Goal](#goal)
- [Status](#status)
- [Requirements](#requirements)
- [Usage](#usage)
  - [Libvirt](#libvirt)
  - [Podman](#podman)
  - [Azure](#azure)
- [Verified Run](#verified-run)
- [Tested on](#tested-on)
- [Design Decisions](#design-decisions)
- [Lessons learned](#lessons-learned)
- [Known Issues](#known-issues)
- [TODO](#todo)

## Goal

One `terraform apply` creates a server, either a libvirt/KVM VM, a rootless Podman
container, or an Azure VM - and runs the [ansible-linux-baseline](https://github.com/tanvir-glide/ansible-linux-baseline) playbook in it.

## Status

### libvirt target

- [x] Terraform imports an Ubuntu 24.04 (Noble) cloud image as a base volume.
- [x] A qcow2 overlay disk is created from the base image, so the 593 MB
      download is shared and never written to.
- [x] cloud-init injects an SSH key and creates the `ubuntu` user on first
      boot.
- [x] The Ansible baseline runs over SSH from a `terraform_data` provisioner.
- [x] Verified: UFW active, fail2ban active, SSH on port 2222, `swap.img` removed,
      zram swap active. See [Verified run](#verified-run).
- [x] The role reboots the VM once after a kernel upgrade, so the zram
      module matches the running kernel.

### Podman target

- [x] Terraform starts an Ubuntu 22.04 container with systemd.
- [x] The container uses rootless Podman. It needs no cloud account.
- [x] The cgroup settings keep systemd running in the container.
- [x] The Ansible baseline runs against the container via
      `containers.podman.podman`.

### azure target

- [x] Terraform creates a resource group, a vnet with a subnet, a public IP,
      and an Ubuntu 24.04 VM.
- [x] The NSG opens port 22 and port 2222. The baseline moves SSH to 2222, so
      the playbook probe needs both ports open.
- [x] Azure creates the admin user and installs the SSH key at VM creation.
      No cloud-init file is needed.
- [x] The module trigger uses the VM's UUID, so a recreated VM runs the
      playbook again.
- [ ] The config passes `validate` and `tflint`. A real apply is not verified
      yet.

## Requirements

### Common

* A Linux host
* Terraform 1.4 or later
* The `ansible-linux-baseline` repository checked out as the `ansible/` submodule:
  ```bash
  git submodule update --init --recursive
  ```
* `ansible-playbook` installed on the host (the provisioner runs it locally, not inside the target).
* The Ansible collections that the role needs:
  ```bash
  ansible-galaxy collection install -r ansible/requirements.yml
  ```

### libvirt target

* KVM/QEMU and libvirt installed, with your user in the `libvirt` group:
  ```bash
  sudo usermod -aG libvirt "$USER"
  # log out and back in
  ```
* The package that provides `mkisofs`. The libvirt provider calls it to make
  the cloud-init ISO. Find the name on your system with
  `rpm -qf "$(which mkisofs)"` or `dpkg -S "$(which mkisofs)"`
* On Rocky Linux and other RHEL-family systems, the libvirt service can be
  `virtqemud` and not `libvirtd`. Use the name that exists on your system
* A storage pool named `default`, active and auto-started:
  ```bash
  virsh pool-list --all
  # if it is missing:
  sudo virsh pool-define-as default dir --target /var/lib/libvirt/images
  sudo virsh pool-build default
  sudo virsh pool-start default
  sudo virsh pool-autostart default
  ```
* An active network named `default`, set to auto-start:
  ```bash
  virsh net-list --all
  virsh net-start default
  virsh net-autostart default
  ```
* An SSH keypair. Terraform reads the public key and gives it to cloud-init,
  which installs it in the `ubuntu` account:
  ```bash
  ssh-keygen -t ed25519 -f ~/.ssh/libvirt_test -N ""
  ```
  The default key path is `~/.ssh/libvirt_test`. To use another key, run
  `terraform apply -var "ssh_key_path=~/.ssh/other_key"`.

* The Ubuntu Noble cloud image downloaded and placed at `libvirt/noble-server-cloudimg-amd64.img` (from https://cloud-images.ubuntu.com/noble/current/). The image is gitignored - it is 593 MB and should not live in the repository.

> The VM uses VNC for its display, not SPICE. QEMU on RHEL 9 and later does not
> include SPICE, so a VM with a SPICE device fails to start.

### podman target

* Rootless Podman with the user socket enabled:
  ```bash
  systemctl --user enable --now podman.socket
  ```

### azure target

* The `az` CLI, with `az login` done.
* An Azure subscription. Terraform needs its ID:
  ```bash
  az account show --query id -o tsv
  ```
* An SSH keypair. Terraform reads the public key and gives it to the VM at
  creation:
  ```bash
  ssh-keygen -t ed25519 -f ~/.ssh/libvirt_test -N ""
  ```
  The default key path is `~/.ssh/libvirt_test`. To use another key, run
  `terraform apply -var "ssh_key_path=~/.ssh/other_key"`.

## Usage

```bash
git clone --recurse-submodules https://github.com/tanvir-glide/terraform-linux-baseline.git
cd terraform-linux-baseline
```

### libvirt

```bash
cd libvirt
terraform init
terraform apply
```

The first apply imports the base image, creates the overlay disk and cloud-init ISO, boots the VM, and runs the Ansible baseline over SSH. When it finishes it prints the VM IP:

```text
vm_ip = "192.168.122.247"
```

Check the result. `running` is a pass for `is-system-running`:

```bash
VM_IP=$(terraform output -raw vm_ip)
ssh -p 2222 -i ~/.ssh/libvirt_test "ubuntu@${VM_IP}" '
  systemctl is-system-running;
  echo "--- failed units ---";
  systemctl --failed --no-legend;
  echo "--- swap ---";
  swapon --show;
  echo "--- UFW ---";
  sudo ufw status | head -5;
  echo "--- fail2ban ---";
  systemctl is-active fail2ban'
```

Expected: `running`, no failed units, `/dev/zram0` in the swap list,
`Status: active` for UFW, and `active` for fail2ban.

> **Note the port:** the baseline moves SSH to `2222`, so `ssh` without `-p 2222` times out once the playbook has run.

> A second `terraform apply` is safe. The playbook's first play waits for
> either SSH port to answer, then runs on the one that did (2222 on a
> hardened host, 22 on a fresh one).

> The first apply reboots the VM once. Ubuntu installs a new kernel during the
> upgrade, and the zram module must match the running kernel. The first run also
> downloads a 113 MB kernel modules package.

Delete the VM and its volumes:

```bash
terraform destroy
```

### podman

```bash
cd podman
terraform init
terraform apply
```

Check the container:

```bash
podman exec test_server systemctl is-system-running
podman exec test_server systemctl --failed --no-legend
```

Expected on rootless Podman: `degraded`. Only `sys-kernel-debug.mount` and
`sys-kernel-tracing.mount` may fail, with `permission denied`. A rootless
container cannot mount `debugfs` and `tracefs`. Any other failed unit is a bug.
The role skips the reboot, the kernel modules package, and zram in a container,
because a container uses the host kernel.

Delete the container:

```bash
terraform destroy
```

> The default socket path is for user ID `1000`. For another user ID, run `terraform apply -var "podman_socket=unix:///run/user/$(id -u)/podman/podman.sock"`.

### azure

```bash
cd azure
terraform init
terraform apply -var "subscription_id=$(az account show --query id -o tsv)"
```

The first apply creates the network, the public IP, and the VM, and then runs
the Ansible baseline over SSH. When it finishes, it prints the VM IP:

```text
vm_ip = "20.101.10.5"
```

Check the result:

```bash
VM_IP=$(terraform output -raw vm_ip)
ssh -p 2222 -i ~/.ssh/libvirt_test "azureuser@${VM_IP}" 'systemctl is-system-running'
```

Expected: `running`.

> **Note the port:** the baseline moves SSH to `2222`, so `ssh` without `-p 2222` times out once the playbook has run. The NSG allows both ports, so a second `terraform apply` is safe.

Delete everything:

```bash
terraform destroy
```

## Verified run

| Target | Command | Time | Result |
| --- | --- | --- | --- |
| libvirt, first run | `terraform apply` | 10 min 56 s | `ok=34 changed=14 failed=0` |
| libvirt, re-run | `terraform apply -replace=module.baseline.terraform_data.run` | 1 min 6 s | `ok=32 changed=2 failed=0` |
| libvirt, 2nd re-run | `terraform apply -replace=module.baseline.terraform_data.run` | 37 s | `ok=31 changed=0 failed=0`|
| libvirt, re-run after the module refactor | `terraform apply -replace=module.baseline.terraform_data.run` | 4 min 37 s | `ok=32 changed=2 failed=0` |
| podman, first run | `terraform apply` | 6 min 4 s | `ok=30 changed=11 failed=0` |

> The first re-run can show `changed=2` when apt finds new packages. The next re-run shows `changed=0`.

After the first libvirt run, the VM passes 11 checks: system state `running`, no
failed units, newest kernel active, zram swap active, `swap.img` removed, UFW
active, UFW rate limit on port 2222, fail2ban active, SSH listening on port 2222,
password login off, and root login off. The checks pass again after a reboot.

## Tested on

- Host OS: Debian Linux with rootless Podman. The libvirt target also ran on
  Rocky Linux <version>
- libvirt target: Ubuntu 24.04 daily cloud image, KVM on an i3-6100U with 8 GB RAM
- podman target: Ubuntu 22.04 container with systemd, rootless Podman
- azure target: config verified with `terraform validate` and `tflint`. A real
  apply is not run yet

## Design decisions

- **Base image vs. overlay disk**: the downloaded image is never written to.
  Each VM gets a QCOW2 overlay, so the 593 MB base is shared and a second VM
  costs a few MB
- **`terraform_data` over `null_resource`**: `terraform_data` is built into
  Terraform 1.4+, has no provider dependency, and its `triggers_replace` is
  explicit
- **`validate` in CI, not `apply`**: nested virtualization on GitHub-hosted
  runners is experimental. The full apply is verified locally; CI guards
  syntax and provider config
- **Molecule deferred to the submodule**: the Ansible role's CI lives in
  `ansible-linux-baseline`. Duplicating it here adds no coverage
- **SSH host key check is off in the libvirt provisioner**: libvirt reuses
  `192.168.122.x` leases, so a new VM on an old IP triggers a "host key
  changed" error. This is fine for a throwaway VM. Use `known_hosts` for a
  real server
- **One shared module runs the playbook**: `modules/ansible_baseline/` holds the
  `ansible-playbook` command, the skip tags, and the trigger hash. Each target
  passes only its inventory and a typed connection object (user, key path,
  connection type). The hash covers the files the run consumes (playbook,
  roles, `ansible.cfg`), so a role change runs the playbook again, and a docs
  change does not. A changed connection or environment also runs it again
- **Readiness lives in the playbook, not Terraform**: the playbook's first play
  waits for the SSH port, waits for systemd in containers, and runs
  `wait_for_connection`. Terraform passes no pre-command, so the connection is
  written once
- **The SSH port is tested with bash, not `nc`**: the playbook's first play
  opens a TCP connection with `/dev/tcp`. This needs no extra package
- **The role reboots the host during the run**: a kernel upgrade needs a reboot
  before the matching zram module can load. The reboot is skipped in
  containers. It is a shortcut: put it behind a variable before the role
  manages production hosts

## Lessons learned

### libvirt
- **The base image and the VM disk are two different files.** Booting the
  downloaded `.img` directly would write into the 593 MB file and make it
  unusable for the next VM. The overlay (`base_volume_id` + a separate
  `libvirt_volume`) keeps the base pristine and starts the VM disk at a few
  MB.

- **Permission denied on the base image is not (only) a Unix permissions
  problem.** Ubuntu's libvirt AppArmor profile restricts which paths the QEMU
  process can open. Fixing `chown` on the file is necessary but not
  sufficient; the local AppArmor abstraction needs an `rwk` rule for the image
  path, e.g. in `/etc/apparmor.d/local/abstractions/libvirt-qemu`:
  ``` bash
  /var/lib/libvirt/images/** rwk,
  ```
  Then do `sudo systemctl reload apparmor && sudo systemctl restart libvirtd`

- **Failed to lock byte 100 is the same AppArmor issue, one permission
  bit later.** QEMU locks its disk files; the `k` in `rwk` is what allows the
  lock. A rule with only `r` gets past the first error and fails on the second.

- **A failed apply can leave a defined-but-not-created domain behind.**
  If `terraform apply` dies after `libvirt_domain.vm` starts being created,
  the next run may fail with `domain already exists`. `virsh undefine <name>`
  clears it; a `terraform import` is the alternative but is more work for a
  throwaway test VM.

- **`systemctl is-system-running` exits non-zero on `degraded`.** Chaining it
  with `&&` to other checks silently skips them. Use `;` between the checks.

- **A task that reports `ok` can hide a failed service.** `zramswap.service`
  failed with `Module zram not found`, and the playbook still reported `ok`,
  because the task had `failed_when: false`. The cloud image has
  `linux-modules-<kernel>` only. The module is in `linux-modules-extra-<kernel>`.
  The apt upgrade installs a new kernel, and the VM keeps the old kernel until a
  reboot, so a package for the running kernel was wrong after the first reboot.
  `systemctl --failed` found the problem. The role now reboots after a kernel
  upgrade, installs the matching package, and fails when the service fails.

- **Accepting `degraded` hid that bug.** The old pass rule was `running` or
  `degraded`. The rule is now `running` for the VM.

- **A re-run needs to find the SSH port.** The baseline moves SSH from port 22 to
  2222, so a provisioner that always uses port 22 cannot connect on the second
  apply. The playbook's first play waits for either port to answer, then pins
  `ansible_port` to the one that did and runs `wait_for_connection`. The old
  probe-then-wait order in Terraform picked port 22 before sshd was up and
  then waited on the wrong port after a reboot.

- **SPICE is not in QEMU on RHEL 9 and later.** The libvirt provider adds a
  SPICE device by default. The domain then fails with `spice graphics are not
  supported with this QEMU`. The VM is headless, so the `graphics` block in
  `libvirt/main.tf` uses VNC.

- **A missing Ansible collection fails late.** The error `couldn't resolve
  module/action` appears when the play reaches the first task that uses the
  collection. Install all collections from `ansible/requirements.yml` before
  the first apply.

### podman
- **Default values cause drift:** Podman sets default values for `network_mode`, `pid_mode`, and `ulimit` blocks when a container starts. Terraform reads those values back and marks them as changes that force replacement.
- **Ignore runtime defaults:** Add `ignore_changes` in the `lifecycle` block for `network_mode`, `pid_mode`, and `ulimit` blocks. Avoid hardcoding `ulimit` numbers because host limits differ across machines.
- **Replacement triggers destroy bugs:** Forced container replacement can trigger a Podman destroy error and block `-replace` or apply steps. Fixing drift with `ignore_changes` stops needless container replacement.
- **A rootless container is `degraded` by design.** `sys-kernel-debug.mount` and
  `sys-kernel-tracing.mount` fail with `permission denied`, because a rootless
  container cannot mount `debugfs` and `tracefs`. Accept these two units and
  nothing else.

### CI (ansible-linux-baseline)
- **A CI step can overwrite the file that it tests.** The dry-run job wrote test
  values to `roles/linux_baseline/vars/main.yml` with `>`. That deleted every other
  variable in the file. The job now passes the test values with `-e @file`.

## Known Issues
- **The role is not fully idempotent.** A re-run reports `changed=2: Reboot to load the new kernel (Debian)` reboots when `/var/run/reboot-required` exists, and `Set permissions on auth.log` reports a change on `/var/log/auth.log`
- **A collection warning appears on `ansible-core` 2.16.** The log shows
  `Collection community.general does not support Ansible version 2.16.19`. The
  playbook still runs. Upgrade `ansible-core` or pin an older collection
  version in `ansible/requirements.yml`

## TODO

### libvirt
- [x] Pin the cloud image to a stable release instead of a daily build, or document the daily URL explicitly
- [ ] Use `for_each` to create Debian, Ubuntu, and Rocky VMs from their respective cloud images. The Ansible role already has `debian.yml` and `redhat.yml` vars
- [x] Add a `validation` block to `disk_bytes` (minimum 5 GiB) and `memory_mb` (minimum 1024).
- [x] Fix zram on Ubuntu

### podman
- [ ] Use `for_each` to create a Debian, an Ubuntu, and a Rocky container
- [ ] Add a `validation` block to one variable

### Repo-wide
- [ ] Add a `verify.sh` that runs the checks, and use it in the README and in CI
- [ ] Pin the collection versions in `ansible/requirements.yml`
- [x] Add a cloud target: `azure/` reuses the same `../ansible` playbook
- [ ] Add more cloud targets (Hetzner, DigitalOcean)
