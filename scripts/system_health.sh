#!/usr/bin/env bash
# System health monitor: CPU, memory, disk and process count.
# Thresholds can be overridden with environment variables.
# Exit codes: 0 = healthy, 1 = at least one alert.
set -euo pipefail
export LC_ALL=C

CPU_THRESHOLD="${CPU_THRESHOLD:-80}"
MEM_THRESHOLD="${MEM_THRESHOLD:-80}"
DISK_THRESHOLD="${DISK_THRESHOLD:-80}"
PROC_THRESHOLD="${PROC_THRESHOLD:-300}"
LOG_FILE="${LOG_FILE:-./system_health.log}"
status=0

log() {
  printf '%s [%s] %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$1" "$2" | tee -a "$LOG_FILE"
}

check() { # name value threshold unit
  if (( $2 > $3 )); then
    log ALERT "$1 is $2$4 (threshold $3$4)"
    status=1
  else
    log OK "$1 is $2$4 (threshold $3$4)"
  fi
}

cpu_usage() { # busy share of CPU time over one second, from /proc/stat
  local u1 n1 s1 i1 w1 q1 sq1 st1 u2 n2 s2 i2 w2 q2 sq2 st2 total idle
  read -r _ u1 n1 s1 i1 w1 q1 sq1 st1 _ < /proc/stat
  sleep 1
  read -r _ u2 n2 s2 i2 w2 q2 sq2 st2 _ < /proc/stat
  idle=$(( (i2 + w2) - (i1 + w1) ))
  total=$(( (u2+n2+s2+i2+w2+q2+sq2+st2) - (u1+n1+s1+i1+w1+q1+sq1+st1) ))
  echo $(( total > 0 ? 100 * (total - idle) / total : 0 ))
}

mem_usage() {
  awk '/^MemTotal:/ {t=$2} /^MemAvailable:/ {a=$2} END {printf "%d", (t-a)*100/t}' /proc/meminfo
}

check "CPU usage" "$(cpu_usage)" "$CPU_THRESHOLD" "%"
check "Memory usage" "$(mem_usage)" "$MEM_THRESHOLD" "%"

while read -r pct mount; do
  check "Disk usage on $mount" "${pct%\%}" "$DISK_THRESHOLD" "%"
done < <(df -P -x tmpfs -x devtmpfs -x squashfs -x overlay 2>/dev/null | awk 'NR>1 {print $5, $6}')

# overlay is excluded above to skip container mounts; always check the root filesystem
if ! df -P -x tmpfs -x devtmpfs -x squashfs -x overlay 2>/dev/null | awk '$6=="/"' | grep -q .; then
  check "Disk usage on /" "$(df -P / | awk 'NR==2 {sub("%","",$5); print $5}')" "$DISK_THRESHOLD" "%"
fi

check "Running processes" "$(ps -e --no-headers | wc -l)" "$PROC_THRESHOLD" ""

echo "Top 5 processes by CPU:"
ps -eo pid,comm,%cpu,%mem --sort=-%cpu | awk 'NR<=6' | tee -a "$LOG_FILE"

exit "$status"
