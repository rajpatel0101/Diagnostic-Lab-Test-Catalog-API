#!/usr/bin/env bash
set -euo pipefail

if [[ $# -ne 1 ]]; then
  echo "Usage: $0 <access-log-path>" >&2
  exit 2
fi

log_file="$1"
if [[ ! -f "$log_file" ]]; then
  echo "Error: log file not found: $log_file" >&2
  exit 1
fi

total=$(wc -l < "$log_file")
fourxx=$(awk '$2 >= 400 && $2 < 500 {count++} END {print count+0}' "$log_file")
fivexx=$(awk '$2 >= 500 && $2 < 600 {count++} END {print count+0}' "$log_file")

echo "Total requests: $total"
echo "HTTP 4xx: $fourxx"
echo "HTTP 5xx: $fivexx"
echo "HTTP 5xx rate: $(awk -v total="$total" -v errors="$fivexx" 'BEGIN {if (total == 0) print "0.00%"; else printf "%.2f%%", (errors/total)*100}')"
echo "Top routes:"
awk '{route=$4; sub(/\?.*/, "", route); count[route]++} END {for (route in count) print count[route], route}' "$log_file" |
  sort -rn |
  head -n 3 |
  awk '{print $2, $1}'
