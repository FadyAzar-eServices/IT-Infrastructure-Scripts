<div align="center">

# Docker Engine & Compose

### Automated installation for Ubuntu

[![Script version](https://img.shields.io/badge/Script-v1.0.0-2496ED?style=flat-square)](./setup-docker.sh)
![Platform](https://img.shields.io/badge/Platform-Ubuntu-E95420?style=flat-square)
![Language](https://img.shields.io/badge/Language-Bash-4EAA25?style=flat-square)
![Mode](https://img.shields.io/badge/Default-PREVIEW-64748B?style=flat-square)

Install Docker Engine, Docker CLI, containerd, Buildx and Compose from Docker's official APT repository.

**Maintainer:** Fady Azar · **Script:** [setup-docker.sh](./setup-docker.sh)

[Quick start](#quick-start) · [Requirements](#requirements) · [Options](#command-options) · [Troubleshooting](#troubleshooting)

</div>

---

## What gets installed

| Component | Purpose |
| :--- | :--- |
| Docker Engine & CLI | Run and manage containers |
| Docker Compose | Manage multi-container applications |
| Docker Buildx | Build container images |
| containerd | Container runtime |

> [!IMPORTANT]
> Designed for a **fresh Ubuntu server or VM**. The default mode is a read-only preview. Existing or conflicting Docker, containerd and Kubernetes installations are refused rather than automatically removed or upgraded.

## Requirements

- Ubuntu 22.04, 24.04, 26.04 or 26.10 with systemd.
- Supported Docker package architecture (amd64, arm64, armhf, ppc64el or s390x).
- Internet connectivity to Docker's APT repository; Docker Hub access for the optional test.
- Sudo privileges for installation.
- A clean runtime environment without existing Docker, containerd or Kubernetes.

> [!WARNING]
> Do not run the installer inside Home Assistant OS, a container, or an existing Kubernetes host. Docker can create firewall/NAT rules, and published ports may bypass UFW input filtering.

---

## Quick start

### 01 · Download

Run this command in a clean working directory. Use the raw file, not the GitHub file-view page.

```bash
wget https://raw.githubusercontent.com/FadyAzar-eServices/IT-Infrastructure-Scripts/main/Docker/setup-docker.sh
```

[Download raw script directly](https://raw.githubusercontent.com/FadyAzar-eServices/IT-Infrastructure-Scripts/main/Docker/setup-docker.sh)

> [!TIP]
> Ensure there is no existing file named `setup-docker.sh` in the download directory. Otherwise, wget may save the new file under a different name.

### 02 · Verify integrity

Check the downloaded script against the SHA-256 checksum for version **1.0.0**.

```bash
echo "2a6640e42bb84df77feab9913d3682a2a07774c9e947bb73e8ad91fee836a738  setup-docker.sh" | sha256sum -c
```

**Expected output:** `setup-docker.sh: OK`

> [!CAUTION]
> If the checksum fails, stop. The checksum is for the original v1.0.0 script. If code on `main` changes, this checksum must be updated. Use a verified immutable tag or commit for repeatable deployments.

### 03 · Preview the installation

```bash
bash -n setup-docker.sh && bash setup-docker.sh --preview
```

The preview checks the host and displays the planned installation. It does not install packages, alter configuration or make network requests.

### 04 · Install and test

Proceed only after the checksum and preview succeed.

```bash
sudo bash setup-docker.sh --apply --test-container
```

The installer configures the official Docker APT repository, installs the required packages, starts Docker and containerd, checks the local daemon, and runs Hello World. The test container is removed; its downloaded image remains cached.

### 05 · Verify

```bash
sudo bash setup-docker.sh --verify
```

<details>
<summary><strong>Additional verification commands</strong></summary>

```bash
sudo docker version
sudo docker compose version
sudo docker buildx version
sudo systemctl status docker --no-pager
```

</details>

---

## Command options

| Option | Description |
| :--- | :--- |
| `--preview` | Read-only preflight; default mode |
| `--apply` | Install on a clean host |
| `--verify` | Validate an existing local installation |
| `--test-container` | Pull/run Hello World; requires `--apply` |
| `--engine-version VERSION` | Select an exact Engine and CLI package version |
| `--version` | Display the installer version |
| `--help` | Display all available options |

### Troubleshooting

Installation logs are saved in a unique directory:

```text
/var/log/docker-setup-<timestamp>-<random>/install.log
```

A failure may leave package or APT repository changes in place. Review the log before retrying; the script does not remove packages or roll back changes automatically.

| Exit code | Result |
| :---: | :--- |
| `0` | Success or successful preview |
| `1` | Command or verification failure |
| `2` | Safety/preflight refusal |
| `3` | Invalid arguments |

## Validation status

- **Verified locally:** Bash syntax, preview control flow, supported-platform detection, official package selection and existing-runtime safeguards.
- **Pending:** full installation and container startup on a target Ubuntu VM.

## Official documentation

- [Install Docker Engine on Ubuntu](https://docs.docker.com/engine/install/ubuntu/)
- [Install Docker Compose plugin](https://docs.docker.com/compose/install/linux/)

---

<div align="center">

[Back to top](#docker-engine--compose) · [Infrastructure scripts repository](../README.md)

</div>
