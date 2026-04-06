#!/bin/bash
# ============================================================
# Persistence Test — Postgres PVC survives pod restart
# ============================================================
NS="rakie"

echo ""
echo "========================================"
echo "  Postgres Persistence Test"
echo "========================================"

echo ""
echo "--- Step 1: Insert a row via checkout ---"
RES=$(curl -s -X POST "http://localhost:80/api/checkout" \
  -H "Content-Type: application/json" \
  -H "X-Request-Id: persist-test-001" \
  -d '{"sku":"SKU-004","quantity":2}')
echo "  Order result: $RES"

echo ""
echo "--- Step 2: Query DB directly before restart ---"
PG_POD=$(kubectl get pod -n $NS -l app=postgres -o jsonpath='{.items[0].metadata.name}')
echo "  Postgres pod: $PG_POD"
echo "  Orders in DB BEFORE restart:"
kubectl exec -n $NS $PG_POD -- \
  psql -U rakie -d rakie -c "SELECT id, request_id, sku, quantity, total_price, status, created_at FROM orders ORDER BY id DESC LIMIT 5;"

echo ""
echo "--- Step 3: Restart Postgres pod ---"
kubectl delete pod -n $NS -l app=postgres
echo "  Waiting for Postgres to come back..."
kubectl rollout status deployment/postgres -n $NS

echo ""
echo "--- Step 4: Query DB AFTER restart ---"
PG_POD=$(kubectl get pod -n $NS -l app=postgres -o jsonpath='{.items[0].metadata.name}')
echo "  New Postgres pod: $PG_POD"
echo "  Orders in DB AFTER restart (data must still be there):"
kubectl exec -n $NS $PG_POD -- \
  psql -U rakie -d rakie -c "SELECT id, request_id, sku, quantity, total_price, status, created_at FROM orders ORDER BY id DESC LIMIT 5;"

echo ""
echo "  ✅ If rows appear above — persistence is confirmed"
echo "========================================"
