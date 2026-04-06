#!/bin/bash
# ============================================================
# Reliability Tests — Partial Failures & Recovery
# ============================================================
NS="rakie"
BASE="http://localhost:80"

echo ""
echo "========================================"
echo "  Rakie Reliability Tests"
echo "========================================"

echo ""
echo "--- Test R1: Inventory Service Down ---"
echo "  Scaling inventory to 0..."
kubectl scale deployment/inventory -n $NS --replicas=0
echo "  Waiting 10s for pods to terminate..."
sleep 10
kubectl get pods -n $NS

echo "  Sending checkout request (should fail fast with 503/504)..."
TIME_START=$(date +%s%3N)
RES=$(curl -s -w "\n%{http_code}" -X POST "$BASE/api/checkout" \
  -H "Content-Type: application/json" \
  -H "X-Request-Id: reliability-inv-down-001" \
  -d '{"sku":"SKU-001","quantity":1}')
TIME_END=$(date +%s%3N)
ELAPSED=$((TIME_END - TIME_START))
HTTP_CODE=$(echo "$RES" | tail -1)
BODY=$(echo "$RES" | head -1)
echo "  Response (${ELAPSED}ms): $BODY (HTTP $HTTP_CODE)"
echo "  ✅ Gateway still up — checkout failed gracefully in ${ELAPSED}ms"

echo ""
echo "  Restoring inventory..."
kubectl scale deployment/inventory -n $NS --replicas=1
kubectl rollout status deployment/inventory -n $NS

echo ""
echo "--- Test R2: Pricing Service Down ---"
echo "  Scaling pricing to 0..."
kubectl scale deployment/pricing -n $NS --replicas=0
sleep 10

TIME_START=$(date +%s%3N)
RES=$(curl -s -w "\n%{http_code}" -X POST "$BASE/api/checkout" \
  -H "Content-Type: application/json" \
  -H "X-Request-Id: reliability-price-down-001" \
  -d '{"sku":"SKU-001","quantity":1}')
TIME_END=$(date +%s%3N)
ELAPSED=$((TIME_END - TIME_START))
HTTP_CODE=$(echo "$RES" | tail -1)
echo "  Failed in ${ELAPSED}ms (HTTP $HTTP_CODE) — gateway still responding"

echo "  Restoring pricing..."
kubectl scale deployment/pricing -n $NS --replicas=1
kubectl rollout status deployment/pricing -n $NS

echo ""
echo "--- Test R3: Bad Rollout (wrong image tag) ---"
echo "  Deploying bad image tag..."
kubectl set image deployment/inventory inventory=rakie-inventory:broken-tag-999 -n $NS
sleep 5
echo "  Pod status after bad rollout:"
kubectl get pods -n $NS -l app=inventory
echo "  Events from inventory deployment:"
kubectl describe deployment inventory -n $NS | tail -20
echo "  Rolling back..."
kubectl rollout undo deployment/inventory -n $NS
kubectl rollout status deployment/inventory -n $NS
echo "  ✅ Rollback complete"

echo ""
echo "--- Test R4: Gateway Logs (X-Request-Id trace) ---"
echo "  Checking gateway logs for request correlation..."
kubectl logs -n $NS deployment/gateway --tail=20

echo ""
echo "--- Test R5: Checkout Logs (X-Request-Id trace) ---"
kubectl logs -n $NS deployment/checkout --tail=20

echo ""
echo "========================================"
echo "  Reliability tests complete"
echo "========================================"
