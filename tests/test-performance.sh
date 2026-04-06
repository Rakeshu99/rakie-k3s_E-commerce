#!/bin/bash
# ============================================================
# Performance Tests — Cold vs Warm Latency
# ============================================================
NS="rakie"
BASE="http://localhost:80"

echo ""
echo "========================================"
echo "  Rakie Performance / KEDA Scaling Tests"
echo "========================================"

echo ""
echo "--- Step 1: Scale checkout to ZERO (simulating idle) ---"
kubectl scale deployment/checkout -n $NS --replicas=0
echo "  Waiting for pods to terminate..."
kubectl wait --for=delete pod -l app=checkout -n $NS --timeout=60s 2>/dev/null || true
sleep 5
echo "  Current replica count:"
kubectl get deployment checkout -n $NS

echo ""
echo "--- Step 2: COLD START latency measurement ---"
echo "  Sending first request (cold — checkout at 0 replicas)..."
TIME_START=$(date +%s%3N)
RES=$(curl -s -w "\n%{http_code}" -X POST "$BASE/api/checkout" \
  -H "Content-Type: application/json" \
  -H "X-Request-Id: perf-cold-001" \
  -d '{"sku":"SKU-001","quantity":1}' \
  --max-time 40)
TIME_END=$(date +%s%3N)
COLD_MS=$((TIME_END - TIME_START))
HTTP_CODE=$(echo "$RES" | tail -1)
echo "  COLD latency: ${COLD_MS}ms (HTTP $HTTP_CODE)"

echo ""
echo "--- Step 3: WARM latency measurements ---"
TOTAL=0
for i in 1 2 3 4 5; do
  T1=$(date +%s%3N)
  curl -s -X POST "$BASE/api/checkout" \
    -H "Content-Type: application/json" \
    -H "X-Request-Id: perf-warm-00$i" \
    -d '{"sku":"SKU-001","quantity":1}' > /dev/null
  T2=$(date +%s%3N)
  MS=$((T2 - T1))
  TOTAL=$((TOTAL + MS))
  echo "  Warm request $i: ${MS}ms"
done
AVG=$((TOTAL / 5))
echo "  WARM average: ${AVG}ms"

echo ""
echo "--- Summary ---"
echo "  Cold latency:  ${COLD_MS}ms  (includes pod startup)"
echo "  Warm average:  ${AVG}ms"
echo "  Overhead:      $((COLD_MS - AVG))ms  (cold start penalty)"

echo ""
echo "--- Step 4: Scale-to-zero evidence ---"
echo "  Waiting for cooldown (checkout idle)..."
kubectl scale deployment/checkout -n $NS --replicas=0
sleep 10
echo "  Replicas after cooldown:"
kubectl get deployment checkout -n $NS
echo "  Pods:"
kubectl get pods -n $NS -l app=checkout

echo ""
echo "--- Step 5: KEDA ScaledObject status ---"
kubectl get scaledobject -n $NS
kubectl describe scaledobject checkout-scaledobject -n $NS

echo ""
echo "========================================"
echo "  Performance tests complete"
echo "========================================"
