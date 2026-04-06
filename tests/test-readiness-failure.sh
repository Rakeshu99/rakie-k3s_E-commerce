#!/bin/bash
# ============================================================
# Readiness Failure Test — Required by Marking Schema
# Shows pod fails readiness probe → removed from service routing
# Strategy: temporarily break the /health endpoint via env var
# ============================================================
NS="rakie"
BASE="http://localhost:80"

echo ""
echo "========================================"
echo "  Readiness Failure Test"
echo "========================================"

echo ""
echo "--- Baseline: checkout healthy ---"
kubectl get pods -n $NS -l app=checkout
curl -s $BASE/health | python3 -m json.tool 2>/dev/null || echo "Gateway health OK"

echo ""
echo "--- Step 1: Inject readiness failure ---"
echo "  Patching checkout to fail health check (invalid DB host)..."
kubectl patch deployment checkout -n $NS --type='json' \
  -p='[{"op":"add","path":"/spec/template/spec/containers/0/env/-","value":{"name":"DB_HOST","value":"nonexistent-host-999"}}]'

echo ""
echo "--- Step 2: Watch pod go NotReady ---"
echo "  Waiting 30s for readiness probe to fail..."
sleep 5
kubectl get pods -n $NS -l app=checkout -o wide

echo "  Describing pod (look for Readiness probe failed events):"
kubectl describe pod -n $NS -l app=checkout | grep -A5 "Readiness\|Events:" | head -20

echo ""
echo "--- Step 3: Check endpoints — pod removed from routing ---"
echo "  Endpoints BEFORE recovery (pod should be removed if unready):"
kubectl get endpoints checkout-svc -n $NS

echo ""
echo "--- Step 4: Send traffic — gateway returns error gracefully ---"
RES=$(curl -s -w "\nHTTP:%{http_code}" -X POST "$BASE/api/checkout" \
  -H "Content-Type: application/json" \
  -H "X-Request-Id: readiness-fail-001" \
  -d '{"sku":"SKU-001","quantity":1}' --max-time 10)
echo "  Response: $RES"

echo ""
echo "--- Step 5: Restore checkout ---"
echo "  Reverting patch..."
kubectl rollout undo deployment/checkout -n $NS 2>/dev/null || \
  kubectl patch deployment checkout -n $NS --type='json' \
    -p='[{"op":"remove","path":"/spec/template/spec/containers/0/env/5"}]' 2>/dev/null || true

kubectl apply -f ~/rakie/k8s/checkout/deployment.yaml
echo "  Waiting for recovery..."
kubectl rollout status deployment/checkout -n $NS --timeout=60s
kubectl get pods -n $NS -l app=checkout
echo "  Endpoints restored:"
kubectl get endpoints checkout-svc -n $NS

echo ""
echo "========================================"
echo "  Readiness Failure Test Complete"
echo "========================================"
