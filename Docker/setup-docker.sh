#!/usr/bin/env bash
# IT Infrastructure Scripts | Docker Engine and Compose Installer
# Maintainer: Fady Azar | Script version: 1.0.0 | 2026-12-28
# Documentation: https://docs.docker.com/engine/install/ubuntu/
# Fresh Ubuntu hosts only. Existing runtimes are never removed or upgraded.
set -Eeuo pipefail
export LC_ALL=C
umask 077

VERSION=1.0.0
MODE=preview
TEST_CONTAINER=0
ENGINE_VERSION=''
LOG=''
WORK=''
REPO_URL=https://download.docker.com/linux/ubuntu
SOURCE_FILE=/etc/apt/sources.list.d/docker.sources
KEY_FILE=/etc/apt/keyrings/docker.asc
PACKAGES=(docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin)
CONFLICTS=(docker.io docker-compose docker-compose-v2 docker-doc docker-buildx podman-docker containerd runc kubelet kubeadm cri-o docker-ce-rootless-extras docker-desktop)
OS_ID='' CODENAME='' ARCH='' OS_PRETTY=''
APT_OPTS=(-o Acquire::AllowInsecureRepositories=false -o Acquire::AllowDowngradeToInsecureRepositories=false -o APT::Get::AllowUnauthenticated=false)

help_text() {
    cat <<'EOF'
Docker Engine + Docker Compose installer | v1.0.0

Usage:
  bash setup-docker.sh                   Read-only preview (default).
  sudo bash setup-docker.sh --apply      Install on a clean Ubuntu host.
  sudo bash setup-docker.sh --verify     Check an existing local Docker Engine.
  sudo bash setup-docker.sh --apply --test-container
                                         Also pull and run hello-world.
  sudo bash setup-docker.sh --apply --engine-version VERSION
                                         Pin Engine and CLI packages to an exact
                                         official repository version.

Options:
  --preview          No writes, package installation, or network requests.
  --apply            Explicitly authorize APT/repository changes and daemon start.
  --verify           Read-only service/CLI validation, no package operations.
  --test-container   Optional Docker Hub pull/run; leaves downloaded image cached.
                     Allowed only with --apply.
  --engine-version   Full apt version string (e.g. epoch:version-release).
                     Allowed only with --apply or --preview.
  --version          Print installer version.
  --help             Print help.

Supported Ubuntu suites (as of 2026-12-28): jammy 22.04, noble 24.04,
resolute 26.04, stonking 26.10. Official Docker package architecture required.

Safety: no uninstall, no automatic upgrades of existing Docker deployments,
no docker-group membership changes, no data deletion and no manual firewall
reconfiguration. Docker itself may create firewall/NAT rules on daemon start.
APT may install or upgrade dependencies. Existing runtimes/configs cause a stop.
Apply creates a unique log under /var/log/docker-setup-*/install.log.

Exit codes: 0 success/preview, 1 command or verification failure,
2 safety/preflight refusal, 3 invalid arguments.
EOF
}

log() { printf '[%s] %-7s %s\n' "$(date '+%H:%M:%S')" "$1" "$2"; }
pass() { log PASS "$*"; }
warn() { log WARNING "$*"; }
info() { log INFO "$*"; }
stop() { log FAIL "$*"; exit 2; }
invalid() { printf 'ERROR: %s\n' "$*" >&2; exit 3; }
has() { command -v "$1" >/dev/null 2>&1; }

parse_args() {
    local mode_set=0
    while (( $# )); do
        case $1 in
            --help|-h) help_text; exit 0 ;;
            --version) printf '%s\n' "$VERSION"; exit 0 ;;
            --preview|--apply|--verify)
                (( mode_set == 0 )) || invalid 'Choose only one operating mode.'
                MODE=${1#--}; mode_set=1; shift ;;
            --test-container) TEST_CONTAINER=1; shift ;;
            --engine-version)
                (( $# >= 2 )) || invalid 'Missing engine version.'
                [[ $2 =~ ^[0-9][A-Za-z0-9.+:~_-]*$ ]] || invalid 'Invalid apt version string.'
                ENGINE_VERSION=$2; shift 2 ;;
            *) invalid "Unknown option: $1" ;;
        esac
    done
    [[ $MODE == apply || $TEST_CONTAINER == 0 ]] || invalid '--test-container requires --apply.'
    [[ $MODE != verify || -z $ENGINE_VERSION ]] || invalid '--engine-version cannot be used with --verify.'
}

valid_platform() {
    local id=$1 codename=$2 arch=$3
    [[ $id == ubuntu ]] || return 1
    case $codename in jammy|noble|resolute|stonking) ;; *) return 1 ;; esac
    case $arch in amd64|arm64|armhf|ppc64el|s390x) ;; *) return 1 ;; esac
}

read_platform() {
    [[ -r /etc/os-release ]] || stop 'Cannot read /etc/os-release.'
    # Shell-compatible OS-release is trusted system metadata, not a user config.
    # shellcheck disable=SC1091
    . /etc/os-release
    OS_ID=${ID:-unknown}
    CODENAME=${UBUNTU_CODENAME:-${VERSION_CODENAME:-unknown}}
    OS_PRETTY=${PRETTY_NAME:-$OS_ID}
    has dpkg || stop 'dpkg not available.'
    ARCH=$(dpkg --print-architecture)
    info "OS: $OS_PRETTY | suite: $CODENAME | arch: $ARCH"
    valid_platform "$OS_ID" "$CODENAME" "$ARCH" || stop 'Unsupported OS/suite/architecture. Fresh supported Ubuntu hosts only.'
    [[ ! -e /.dockerenv && ! -e /run/.containerenv ]] || stop 'Container detected. Use a dedicated Ubuntu host or VM.'
    if has systemd-detect-virt && systemd-detect-virt --container >/dev/null 2>&1; then
        stop 'Container environment detected. Nested Docker installation is not supported.'
    fi
    [[ -d /run/systemd/system ]] && has systemctl || stop 'A running systemd host is required.'
    pass 'Platform preflight'
}

package_state() {
    dpkg-query -W -f='${db:Status-Status}' "$1" 2>/dev/null || true
}

package_present() {
    local s
    s=$(package_state "$1")
    [[ -n $s && $s != not-installed && $s != config-files ]]
}

package_installed() { [[ $(package_state "$1") == installed ]]; }

official_count() {
    local n=0 p
    for p in "${PACKAGES[@]}"; do
        if package_installed "$p"; then n=$((n+1)); fi
    done
    printf '%s\n' "$n"
}

verify_docker() {
    local p missing=0 errors=0 result
    info 'Local Docker verification'
    for p in "${PACKAGES[@]}"; do
        if package_installed "$p"; then pass "$p: $(dpkg-query -W -f='${Version}' "$p")"
        else warn "$p not installed"; missing=1; fi
    done
    if (( missing )); then log FAIL 'Official package set is incomplete.'; return 1; fi
    for p in docker.service containerd.service; do
        if systemctl is-active --quiet "$p"; then pass "$p running"; else log FAIL "$p not active"; errors=1; fi
        if systemctl is-enabled --quiet "$p"; then pass "$p enabled"; else warn "$p not enabled at boot"; fi
    done
    if ! has docker || ! has timeout; then log FAIL 'docker or timeout command unavailable.'; return 1; fi
    if result=$(timeout -k 3 30 env -u DOCKER_HOST -u DOCKER_CONTEXT docker --host unix:///var/run/docker.sock version --format 'Client={{.Client.Version}} Server={{.Server.Version}}'); then
        pass "$result"
    else log FAIL 'Cannot query the local daemon. Try --verify with sudo.'; errors=1; fi
    if result=$(timeout -k 3 30 docker compose version); then pass "$result"; else log FAIL 'Compose plugin unavailable.'; errors=1; fi
    if result=$(timeout -k 3 30 docker buildx version); then pass "$result"; else log FAIL 'Buildx plugin unavailable.'; errors=1; fi
    return "$errors"
}

fresh_preflight() {
    local p s found=0 audit file
    for p in "${PACKAGES[@]}" "${CONFLICTS[@]}"; do
        if package_present "$p"; then
            s=$(package_state "$p"); warn "Existing package: $p ($s)"; found=1
        fi
    done
    (( found == 0 )) || stop 'Existing runtime or partial installation. No packages will be removed or upgraded.'
    for p in docker dockerd containerd kubelet k3s rke2; do
        if has "$p"; then warn "Existing executable: $p"; found=1; fi
    done
    for p in /etc/docker/daemon.json /etc/docker /var/lib/docker /var/lib/containerd /etc/containerd /etc/kubernetes /var/lib/kubelet /var/lib/rancher /run/docker.sock /run/containerd/containerd.sock; do
        if [[ -e $p || -L $p ]]; then warn "Existing runtime state: $p"; found=1; fi
    done
    if has pgrep; then
        for p in dockerd containerd kubelet k3s rke2; do
            if pgrep -x "$p" >/dev/null 2>&1; then warn "Runtime process detected: $p"; found=1; fi
        done
    fi
    (( found == 0 )) || stop 'Existing runtime or configuration detected. Use a clean VM or perform manual migration.'
    [[ ! -e $SOURCE_FILE && ! -L $SOURCE_FILE && ! -e $KEY_FILE && ! -L $KEY_FILE ]] || stop 'Docker apt source/key already exists; inspect it before continuing.'
    # Reject older or duplicate Docker apt repositories, including commented entries.
    for file in /etc/apt/sources.list /etc/apt/sources.list.d/*.list /etc/apt/sources.list.d/*.sources; do
        [[ -f $file ]] || continue
        if grep -Fq 'download.docker.com' "$file"; then stop "Existing Docker repository reference: $file"; fi
    done
    audit=$(dpkg --audit 2>&1) || stop 'Unable to audit dpkg.'
    [[ -z $audit ]] || stop "Package database needs attention: $audit"
    pass 'No existing Docker/Kubernetes runtimes or repository conflicts detected'
    if has ufw; then
        warn 'UFW is installed. Docker-published ports may bypass UFW input filtering.'
    fi
    warn 'Docker daemon can create its own firewall/NAT rules. Check your network exposure before publishing ports.'
}

show_plan() {
    info "Installer version: $VERSION | mode: $MODE"
    info 'Planned changes (only with --apply):'
    printf '%s\n' \
        '  1. Update apt metadata and install required dependencies.' \
        "  2. Download Docker signing key over HTTPS to $KEY_FILE." \
        "  3. Create scoped deb822 source $SOURCE_FILE." \
        '  4. Refresh metadata, select versions from the official repository, simulate and install packages.' \
        '  5. Enable/start Docker and containerd; validate local Engine, Compose and Buildx.'
    info "Packages: ${PACKAGES[*]}"
    info "Requested Engine/CLI version: ${ENGINE_VERSION:-Latest official repository candidate}"
    if (( TEST_CONTAINER )); then info 'Optional Docker Hub hello-world pull/run is enabled.'; fi
    info 'No manual firewall edits, user group changes, OS full-upgrade or data cleanup.'
}

# Select a version only if listed by apt-cache madison for the official Ubuntu
# stable channel and current architecture. Exact version strings avoid picking
# alternate-version candidates from other repositories.
official_version() {
    local pkg=$1 wanted=${2:-} listing
    listing=$(apt-cache madison "$pkg") || return 1
    awk -F'|' -v base="$REPO_URL" -v suite="$CODENAME/stable" -v arch="$ARCH" -v want="$wanted" '
      {v=$2; sub(/^[[:space:]]+/,"",v);sub(/[[:space:]]+$/,"",v);
       n=split($3,a,/[[:space:]]+/);
       official=0;
       for(i=1;i<=n;i++)if(a[i]==base && a[i+1]==suite && a[i+2]==arch && a[i+3]=="Packages"){official=1;break}
       if(official && (want==""||v==want) && chosen=="")chosen=v;
       if(!official && v!="")other[v]=1}
      END{if(chosen==""||other[chosen])exit 1;print chosen}' <<< "$listing"
}

on_exit() {
    local rc=$?
    if [[ -n $WORK && -d $WORK ]]; then rm -rf -- "$WORK"; fi
    if (( rc != 0 )) && [[ -n $LOG ]]; then
        warn "Installation did not complete (exit $rc). Review $LOG; no automatic rollback or removal of packages/configuration was attempted."
    fi
}
on_error() {
    local rc=$?
    log FAIL "Command failed at line ${BASH_LINENO[0]} (exit $rc)."
    exit 1
}

apply_install() {
    local logdir tmpkey tmpsource p version wanted plan
    local -a install_specs=()
    (( EUID == 0 )) || stop 'Apply requires root. Run with sudo.'
    for p in apt-get apt-cache dpkg-query curl install mktemp grep awk tee cmp timeout; do
        # curl may be absent and will be installed as a prerequisite.
        [[ $p == curl ]] && continue
        has "$p" || stop "Required tool missing: $p"
    done
    logdir=$(mktemp -d "/var/log/docker-setup-$(date '+%Y%m%d-%H%M%S')-XXXXXX")
    LOG=$logdir/install.log
    : > "$LOG"
    # Log via a process substitution; stdout/stderr stay visible.
    exec > >(tee -a "$LOG") 2>&1
    trap on_exit EXIT
    trap on_error ERR
    info "Log: $LOG"
    WORK=$(mktemp -d "$logdir/work-XXXXXX")
    tmpkey=$WORK/docker.asc
    tmpsource=$WORK/docker.sources
    export DEBIAN_FRONTEND=noninteractive
    apt-get "${APT_OPTS[@]}" -o APT::Update::Error-Mode=any update
    apt-get "${APT_OPTS[@]}" -y --no-remove install ca-certificates curl gnupg
    pass 'Prerequisite packages available'

    curl --proto '=https' --proto-redir '=https' --tlsv1.2 --fail --show-error --silent --location --retry 3 --connect-timeout 15 --max-time 90 "$REPO_URL/gpg" -o "$tmpkey"
    # Validate key format, display fingerprint to log. HTTPS + scoped Signed-By
    # follow official documentation; no hard-coded fingerprint/rotation policy.
    mkdir -m 0700 "$WORK/gnupg"
    gpg --homedir "$WORK/gnupg" --batch --show-keys --with-fingerprint "$tmpkey"
    cat > "$tmpsource" <<EOF
Types: deb
URIs: $REPO_URL
Suites: $CODENAME
Components: stable
Architectures: $ARCH
Signed-By: $KEY_FILE
EOF
    # Re-check immediately before writing; use no-clobber semantics for new files.
    [[ ! -e $KEY_FILE && ! -L $KEY_FILE && ! -e $SOURCE_FILE && ! -L $SOURCE_FILE ]] || stop 'Repository files appeared during preflight. No overwrite attempted.'
    install -m 0755 -d /etc/apt/keyrings /etc/apt/sources.list.d
    ( set -o noclobber; cat "$tmpkey" > "$KEY_FILE" )
    chmod 0644 "$KEY_FILE"
    ( set -o noclobber; cat "$tmpsource" > "$SOURCE_FILE" )
    chmod 0644 "$SOURCE_FILE"
    pass 'Official scoped Docker apt source created'

    apt-get "${APT_OPTS[@]}" -o APT::Update::Error-Mode=any update
    for p in "${PACKAGES[@]}"; do
        wanted=''
        [[ $p == docker-ce || $p == docker-ce-cli ]] && wanted=$ENGINE_VERSION
        version=$(official_version "$p" "$wanted") || stop "No matching official stable package for $p (${wanted:-latest})."
        install_specs+=("$p=$version")
        info "Selected $p=$version"
    done
    plan=$(apt-get "${APT_OPTS[@]}" -s --no-remove install "${install_specs[@]}")
    printf '%s\n' "$plan"
    if grep -q '^Remv ' <<< "$plan"; then stop 'APT simulation proposes package removal.'; fi
    apt-get "${APT_OPTS[@]}" -y --no-remove install "${install_specs[@]}"
    pass 'Docker packages installed'

    systemctl enable --now containerd.service docker.service
    verify_docker || { log FAIL 'Post-install verification failed.'; exit 1; }
    if (( TEST_CONTAINER )); then
        info 'Pulling and running hello-world from Docker Hub (image remains cached).'
        timeout -k 5 180 env -u DOCKER_HOST -u DOCKER_CONTEXT docker --host unix:///var/run/docker.sock run --rm hello-world
        pass 'Test container completed'
    fi
    pass 'Docker installation and local verification completed.'
    info "Full log: $LOG"
}

main() {
    local n
    parse_args "$@"
    read_platform
    if [[ $MODE == verify ]]; then verify_docker || exit 1; return 0; fi
    n=$(official_count)
    if (( n == ${#PACKAGES[@]} )); then
        info 'All official Docker packages are already installed; no changes will be made.'
        if [[ $MODE == preview ]]; then
            info 'Run with --verify (sudo recommended) for the existing daemon.'
        else
            warn 'Apply, requested version and test-container options are not acted upon on an existing installation.'
            verify_docker || exit 1
        fi
        return 0
    fi
    fresh_preflight
    show_plan
    if [[ $MODE == preview ]]; then
        pass 'PREVIEW COMPLETE. No changes or network requests performed.'
        info 'Run sudo bash setup-docker.sh --apply when ready.'
    else apply_install; fi
}

if [[ ${BASH_SOURCE[0]} == "$0" ]]; then main "$@"; fi
