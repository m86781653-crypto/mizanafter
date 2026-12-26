#!/usr/bin/env bash
set -euo pipefail
export LC_ALL=C

mode=${1:---diagnose}
if [[ "$mode" != --diagnose && "$mode" != --check-budget ]]; then
  printf 'Usage: %s [--diagnose|--check-budget]\n' "$0" >&2
  exit 64
fi

df -h
df -i
lsblk -o NAME,SIZE,TYPE,FSTYPE,MOUNTPOINTS
free -h
printf 'Visible logical CPUs: %s\n' "$(nproc)"
for file in /sys/fs/cgroup/{memory.max,cpu.max}; do
  if [[ -r "$file" ]]; then printf '%s: %s\n' "$file" "$(cat "$file")"; fi
done

# Do not emit daemon proxy settings, registry configuration or credentials.
endpoint="$(docker context inspect --format '{{.Endpoints.docker.Host}}' "$(docker context show)")"
if [[ -n "${DOCKER_HOST:-}" && -z "${DOCKER_CONTEXT:-}" ]]; then endpoint="$DOCKER_HOST"; fi
if [[ "$endpoint" != unix:///* ]]; then
  printf 'Docker capacity gate blocked: the daemon does not use a local Unix socket.\n' >&2
  exit 1
fi
docker info --format 'Docker server={{.ServerVersion}} root={{.DockerRootDir}} storage-driver={{.Driver}} CPUs={{.NCPU}} memory-bytes={{.MemTotal}} driver-status={{json .DriverStatus}}'
docker system df
root="$(docker info --format '{{.DockerRootDir}}')"
if [[ "$root" != /* || "$root" == / || ! -d "$root" ]]; then
  printf 'Docker capacity gate blocked: the daemon storage path is not visible from the measurement shell.\n' >&2
  exit 1
fi

printf 'Docker data-root filesystem as seen by the measurement shell\n'
findmnt -T "$root" -n -o TARGET,FSTYPE
df -PB1 "$root"
df -Pi "$root"
if [[ -d /var/lib/containerd ]]; then
  printf 'Candidate containerd filesystem; verify the configured snapshotter root before using this measurement\n'
  df -PB1 /var/lib/containerd
  df -Pi /var/lib/containerd
fi

if [[ "$mode" == --diagnose ]]; then exit 0; fi

# Supply thresholds from a measured comparable full-stack run and a documented
# reserve. A shell-visible directory is not proof of the daemon's mount.
if [[ "${MIZAN_DOCKER_FILESYSTEM_CONFIRMED:-}" != yes ]]; then
  printf 'Capacity gate blocked: confirm the daemon and snapshotter backing filesystems and the measurement scope first.\n' >&2
  exit 1
fi
driver_status="$(docker info --format '{{json .DriverStatus}}')"
if [[ "$driver_status" == *containerd* ]]; then
  printf 'Capacity gate blocked: the containerd snapshotter needs its own verified capacity gate.\n' >&2
  exit 1
fi
for name in MIZAN_MIN_DOCKER_FREE_BYTES MIZAN_MIN_DOCKER_FREE_INODES MIZAN_MIN_AVAILABLE_MEMORY_BYTES MIZAN_MIN_LOGICAL_CPUS; do
  if [[ ! "${!name:-}" =~ ^[1-9][0-9]{0,14}$ ]]; then
    printf 'Capacity gate blocked: %s is missing or invalid. Supply a measured positive budget.\n' "$name" >&2
    exit 1
  fi
done
bytes="$(df -PB1 "$root" | awk 'END {print $4}')"
inodes="$(df -Pi "$root" | awk 'END {print $4}')"
read -r available_memory _ < <(awk '/^MemAvailable:/ {print $2, $3}' /proc/meminfo)
memory="$((available_memory * 1024))"
cpus="$(nproc)"
if [[ -r /sys/fs/cgroup/memory.max && -r /sys/fs/cgroup/memory.current ]]; then
  read -r memory_limit </sys/fs/cgroup/memory.max
  read -r memory_used </sys/fs/cgroup/memory.current
  if [[ "$memory_limit" =~ ^[0-9]+$ && "$memory_used" =~ ^[0-9]+$ ]]; then
    headroom=$((memory_limit > memory_used ? memory_limit - memory_used : 0))
    if (( headroom < memory )); then memory="$headroom"; fi
  fi
fi
if [[ -r /sys/fs/cgroup/cpu.max ]]; then
  read -r quota period </sys/fs/cgroup/cpu.max
  if [[ "$quota" =~ ^[0-9]+$ && "$period" =~ ^[1-9][0-9]*$ ]]; then
    whole_cpus=$((quota / period))
    if (( whole_cpus < cpus )); then cpus="$whole_cpus"; fi
  fi
fi
if [[ ! "$bytes" =~ ^[0-9]+$ || ! "$inodes" =~ ^[0-9]+$ ]]; then
  printf 'Capacity gate blocked: filesystem capacity did not resolve to numeric values.\n' >&2
  exit 1
fi
failed=0
check() {
  if (( $2 < $3 )); then failed=1; fi
  printf '%s observed=%s required=%s\n' "$1" "$2" "$3"
}
check docker_free_bytes "$bytes" "$MIZAN_MIN_DOCKER_FREE_BYTES"
check docker_free_inodes "$inodes" "$MIZAN_MIN_DOCKER_FREE_INODES"
check shell_available_memory_bytes "$memory" "$MIZAN_MIN_AVAILABLE_MEMORY_BYTES"
check shell_whole_logical_cpus "$cpus" "$MIZAN_MIN_LOGICAL_CPUS"
exit "$failed"
