#!/usr/bin/env bash
# ==========================================================
# Author  : Fady Azar
# Project : IT-Infrastructure-Scripts
# Script  : system-info.sh
# Version : 1.0.0
# Purpose : Display Linux system information
# ==========================================================

set -euo pipefail

echo "=========================================="
echo "       LINUX SYSTEM INFORMATION"
echo "=========================================="

echo "Hostname     : $(hostname)"
echo "Kernel       : $(uname -r)"
echo "Architecture : $(uname -m)"
echo "Date         : $(date)"
echo "Uptime       : $(uptime -p)"

echo
echo "=== OPERATING SYSTEM ==="
cat /etc/os-release

echo
echo "=== MEMORY ==="
free -h

echo
echo "=== DISK SPACE ==="
df -h

echo
echo "=== NETWORK INTERFACES ==="
ip -br address

echo
echo "=========================================="
echo "System information collected successfully."
echo "=========================================="
