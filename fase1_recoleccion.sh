#!/bin/bash
# Fase 1 — Recolección de información del sistema
# Recolecta: CPU, RAM, Disco y Logs de SystemHealthMonitor
# Salida: fase1_datos.csv

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TIMESTAMP=$(date '+%Y-%m-%dT%H:%M:%S')
CSV_FILE="${SCRIPT_DIR}/fase1_datos.csv"

# Encabezados CSV
echo "timestamp,metric,value,unit" > "$CSV_FILE"

# --- CPU ---
read -r CPU_US CPU_SY CPU_IDLE <<< $(top -bn1 | grep '^%Cpu' | awk -F'[:,]' '{gsub(/[^0-9.]/, "", $2); gsub(/[^0-9.]/, "", $3); gsub(/[^0-9.]/, "", $5); print $2, $3, $5}')
CPU_USED=$(echo "${CPU_US:-0} + ${CPU_SY:-0}" | bc 2>/dev/null)

echo "${TIMESTAMP},cpu_usage,${CPU_USED},percent" >> "$CSV_FILE"

# --- MEMORIA RAM ---
read -r RAM_TOTAL RAM_USED RAM_FREE RAM_AVAILABLE <<< $(free -m | awk '/^Mem:/ {print $2, $3, $4, $7}')

echo "${TIMESTAMP},ram_total,${RAM_TOTAL},MiB" >> "$CSV_FILE"
echo "${TIMESTAMP},ram_used,${RAM_USED},MiB" >> "$CSV_FILE"
echo "${TIMESTAMP},ram_free,${RAM_FREE},MiB" >> "$CSV_FILE"
echo "${TIMESTAMP},ram_available,${RAM_AVAILABLE},MiB" >> "$CSV_FILE"

# --- DISCO ---
read -r DISK_SIZE DISK_USED DISK_AVAIL DISK_USE_PERCENT <<< $(df -h / | awk 'NR==2 {print $2, $3, $4, $5}')

echo "${TIMESTAMP},disk_size,${DISK_SIZE},bytes" >> "$CSV_FILE"
echo "${TIMESTAMP},disk_used,${DISK_USED},bytes" >> "$CSV_FILE"
echo "${TIMESTAMP},disk_available,${DISK_AVAIL},bytes" >> "$CSV_FILE"
echo "${TIMESTAMP},disk_use_percent,${DISK_USE_PERCENT},percent" >> "$CSV_FILE"

# --- LOGS SYSTEMHEALTHMONITOR ---
LOG_FILE="/var/log/syslog"
if [ -f "$LOG_FILE" ]; then
    LOG_DATA=$(grep 'SystemHealthMonitor' "$LOG_FILE" 2>/dev/null || true)
elif command -v sudo &>/dev/null; then
    LOG_DATA=$(sudo grep 'SystemHealthMonitor' "$LOG_FILE" 2>/dev/null || true)
else
    LOG_DATA=""
fi

if [ -n "$LOG_DATA" ]; then
    LOG_COUNT=$(echo "$LOG_DATA" | wc -l)
    INFO_COUNT=$(echo "$LOG_DATA" | grep -c 'INFO' || true)
    WARN_COUNT=$(echo "$LOG_DATA" | grep -c 'WARNING' || true)
    CRIT_COUNT=$(echo "$LOG_DATA" | grep -c 'CRITICAL' || true)

    echo "${TIMESTAMP},log_total,${LOG_COUNT},events" >> "$CSV_FILE"
    echo "${TIMESTAMP},log_info,${INFO_COUNT},events" >> "$CSV_FILE"
    echo "${TIMESTAMP},log_warning,${WARN_COUNT},events" >> "$CSV_FILE"
    echo "${TIMESTAMP},log_critical,${CRIT_COUNT},events" >> "$CSV_FILE"

    # Guardar logs individuales en CSV
    while IFS= read -r line; do
        LOG_LEVEL=$(echo "$line" | grep -oE '(INFO|WARNING|CRITICAL)' || echo "UNKNOWN")
        LOG_MSG=$(echo "$line" | sed 's/,/;/g')
        echo "${TIMESTAMP},log_event,${LOG_LEVEL},${LOG_MSG}" >> "$CSV_FILE"
    done <<< "$LOG_DATA"

else
    echo "${TIMESTAMP},log_total,0,events" >> "$CSV_FILE"
fi

echo "Recolección completada:"
echo "  CSV: ${CSV_FILE}"
