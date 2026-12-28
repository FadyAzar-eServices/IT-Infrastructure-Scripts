# Docker Engine & Docker Compose — Installation Guide

Automated installation of Docker Engine, Docker CLI, containerd, Docker Buildx and the Docker Compose plugin using Docker's official APT repository.

**Script:** [setup-docker.sh](./setup-docker.sh)  
**Script version:** 1.0.0  
**Maintainer:** Fady Azar

## Prerequisites

- A fresh, supported Ubuntu server or VM running systemd (Ubuntu 22.04, 24.04, 26.04 or 26.10).
- Internet connectivity to Docker's official APT repository and, for the optional container test, Docker Hub.
- A user with sudo privileges.
- No existing Docker, containerd or Kubernetes installation.

> **Important:** This installer is for fresh Ubuntu hosts, not Home Assistant OS, containers, or migration of an existing Docker deployment. Starting Docker can create firewall/NAT rules, and published container ports may bypass UFW input filtering.

## 1. Download the script

Run the following in a clean working directory. Use the raw URL rather than the GitHub file-view URL:

```bash
wget -O setup-docker.sh https://raw.githubusercontent.com/FadyAzar-eServices/IT-Infrastructure-Scripts/main/Docker/setup-docker.sh
```

The `-O` option writes to the named file and overwrites an existing file with that name.

## 2. Verify file integrity

Compare the downloaded file with the expected SHA-256 checksum for script version **1.0.0**:

```bash
echo "2a6640e42bb84df77feab9913d3682a2a07774c9e947bb73e8ad91fee836a738  setup-docker.sh" | sha256sum -c
```

Expected result:

```text
setup-docker.sh: OK
```

If the verification fails, stop and inspect the downloaded file and its version. The checksum applies to the original v1.0.0 script; when the script on `main` changes, its published checksum must be updated. For repeatable deployments, prefer a verified, version-specific Git tag or commit.

## 3. Test without making changes

Validate Bash syntax and run the pre-installation preview:

```bash
bash -n setup-docker.sh && bash setup-docker.sh --preview
```

The preview performs preflight checks and displays planned actions without installing packages, changing configuration or making outbound network requests.

Proceed only when the checksum and preview both succeed.

## 4. Install Docker

```bash
sudo bash setup-docker.sh --apply --test-container
```

The installer configures Docker's official APT repository, installs the required packages, starts the Docker and containerd services, verifies the local installation and runs the optional Hello World container. The test container is removed automatically, but its downloaded image remains cached.

The installer refuses existing or conflicting runtime installations rather than removing or upgrading them automatically. A failed installation may leave package or repository changes in place; review its log before retrying.

## 5. Verify an existing installation

```bash
sudo bash setup-docker.sh --verify
```

Additional checks:

```bash
sudo docker version
sudo docker compose version
sudo docker buildx version
sudo systemctl status docker --no-pager
```

## Available options

| Option | Purpose |
|---|---|
| `--preview` | Read-only preflight and planned actions (default). |
| `--apply` | Install Docker Engine and related components. |
| `--verify` | Verify the existing local Docker installation. |
| `--test-container` | Pull and run Hello World after a fresh installation; requires `--apply`. |
| `--engine-version VERSION` | Select an exact official Docker Engine and CLI package version. |
| `--version` | Display the installer version. |
| `--help` | Display available options. |

## Installation logs

The apply operation creates a unique log at:

```text
/var/log/docker-setup-<timestamp>-<random>/install.log
```

## Exit codes

| Code | Meaning |
|---:|---|
| 0 | Success or successful preview |
| 1 | Command or verification failure |
| 2 | Safety/preflight refusal |
| 3 | Invalid arguments |

## Validation status

Bash syntax, preview flow, supported-platform detection, official package selection and existing-runtime safeguards were tested locally. Full installation on a target Ubuntu VM is still pending validation.

## Official documentation

- [Install Docker Engine on Ubuntu](https://docs.docker.com/engine/install/ubuntu/)
- [Install Docker Compose plugin](https://docs.docker.com/compose/install/linux/)