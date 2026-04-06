#!/bin/bash
# ============================================================
# Tail Latency Test — p50, p95, p99
# Runs 20 warm requests and calculates percentiles
# ============================================================
BASE="http://localhost:80"
NS="rakie"
RESULTS=()

echo ""
echo "========================================"
echo "  Tail Latency Test (p50 / p95 / p99)"
echo "========================================"

echo ""
echo "--- Ensuring checkout is warm (1 replica) ---"
kubectl scale deployment/checkout -n $NS --replicas=1 2>/dev/null || true
kubectl rollout status deployment/checkout -n $NS --timeout=60s
sleep 3

echo ""
echo "--- Running 20 warm requests ---"
for i in $(seq 1 20); do
  START=$(date +%s%3N)
  curl -s -X POST "$BASE/api/checkout" \
    -H "Content-Type: application/json" \
    -H "X-Request-Id: latency-${i}" \
    -d '{"sku":"SKU-001","quantity":1}' > /dev/null
  END=$(date +%s%3N)
  MS=$((END - START))
  RESULTS+=($MS)
  echo "  Request $i: ${MS}ms"
done

echo ""
echo "--- Calculating Percentiles ---"
SORTED=($(printf '%s\n' "${RESULTS[@]}" | sort -n))
COUNT=${#SORTED[@]}
MIN=${SORTED[0]}
MAX=${SORTED[$((COUNT-1))]}
SUM=0
for v in "${RESULTS[@]}"; do SUM=$((SUM+v)); done
AVG=$((SUM/COUNT))

# p50
P50_IDX=$(echo "scale=0; ($COUNT * 50 / 100) - 1" | bc)
P50_IDX=$(( P50_IDX < 0 ? 0 : P50_IDX ))
P50=${SORTED[$P50_IDX]}

# p95
P95_IDX=$(echo "scale=0; ($COUNT * 95 / 100) - 1" | bc)
P95_IDX=$(( P95_IDX < 0 ? 0 : P95_IDX ))
P95=${SORTED[$P95_IDX]}

# p99
P99_IDX=$(echo "scale=0; ($COUNT * 99 / 100) - 1" | bc)
P99_IDX=$(( P99_IDX < 0 ? 0 : P99_IDX ))
P99=${SORTED[$P99_IDX]}

echo ""
echo "========================================"
echo "  Warm Latency Results (n=20)"
echo "========================================"
echo "  Min:  ${MIN}ms"
echo "  p50:  ${P50}ms  (median)"
echo "  p95:  ${P95}ms  (95th percentile)"
echo "  p99:  ${P99}ms  (99th percentile)"
echo "  Max:  ${MAX}ms"
echo "  Avg:  ${AVG}ms"
echo "========================================"
echo ""
echo "  All raw values (sorted): ${SORTED[*]}"
