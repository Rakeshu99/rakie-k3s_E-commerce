#!/bin/bash
# ============================================================
# Functional Tests — Rakie Checkout System
# ============================================================
BASE="http://localhost:80"
PASS=0; FAIL=0

pass() { echo "  ✅ PASS: $1"; PASS=$((PASS+1)); }
fail() { echo "  ❌ FAIL: $1"; FAIL=$((FAIL+1)); }

echo ""
echo "========================================"
echo "  Rakie Functional Tests"
echo "========================================"

echo ""
echo "--- 1. Health Checks ---"
STATUS=$(curl -s -o /dev/null -w "%{http_code}" $BASE/health)
BODY=$(curl -s "$BASE/health")

if [ "$STATUS" = "200" ]; then
    echo "  Response: $BODY"
    echo "$BODY" | grep -q '"status":"ok"' && pass "Gateway /health returns 200 with correct status" || fail "Gateway /health (incorrect response)"
else
    fail "Gateway /health returned $STATUS"
fi

echo ""
echo "--- 2. Ping ---"
RES=$(curl -s "$BASE/api/ping")
echo "  Response: $RES"
echo "$RES" | grep -q '"pong":true' && pass "ping returns pong" || fail "ping response malformed"

echo ""
echo "--- 3. Architecture ---"
RES=$(curl -s "$BASE/api/arch")
echo "  Response: $RES"
echo "$RES" | grep -q '"arch"' && pass "/api/arch returns architecture" || fail "/api/arch failed"

echo ""
echo "--- 4. Happy Path: Valid SKU in-stock ---"
RES=$(curl -s -X POST "$BASE/api/checkout" \
  -H "Content-Type: application/json" \
  -H "X-Request-Id: test-happy-001" \
  -d '{"sku":"SKU-001","quantity":1}')
echo "  Response: $RES"
echo "$RES" | grep -q '"status":"confirmed"' && pass "Happy path checkout confirmed" || fail "Happy path checkout failed"

echo ""
echo "--- 5. Edge Case: Out-of-stock SKU ---"
RES=$(curl -s -w "\n%{http_code}" -X POST "$BASE/api/checkout" \
  -H "Content-Type: application/json" \
  -H "X-Request-Id: test-oos-001" \
  -d '{"sku":"SKU-003","quantity":1}')
HTTP_CODE=$(echo "$RES" | tail -1)
BODY=$(echo "$RES" | head -1)
echo "  Response: $BODY (HTTP $HTTP_CODE)"
[ "$HTTP_CODE" = "409" ] && pass "Out-of-stock returns 409" || fail "Out-of-stock should be 409 (got $HTTP_CODE)"
echo "$BODY" | grep -q '"error":"insufficient stock"' && pass "Out-of-stock returns error message" || fail "No error message in response"

echo ""
echo "--- 6. Edge Case: Invalid SKU ---"
RES=$(curl -s -w "\n%{http_code}" -X POST "$BASE/api/checkout" \
  -H "Content-Type: application/json" \
  -H "X-Request-Id: test-invalid-001" \
  -d '{"sku":"SKU-INVALID","quantity":1}')
HTTP_CODE=$(echo "$RES" | tail -1)
BODY=$(echo "$RES" | head -1)
echo "  Response: $BODY (HTTP $HTTP_CODE)"
[ "$HTTP_CODE" = "404" ] && pass "Invalid SKU returns 404" || fail "Invalid SKU should be 404 (got $HTTP_CODE)"

echo ""
echo "--- 7. Edge Case: Missing SKU field ---"
RES=$(curl -s -w "\n%{http_code}" -X POST "$BASE/api/checkout" \
  -H "Content-Type: application/json" \
  -H "X-Request-Id: test-missing-001" \
  -d '{"quantity":1}')
HTTP_CODE=$(echo "$RES" | tail -1)
echo "  HTTP: $HTTP_CODE"
[ "$HTTP_CODE" = "400" ] && pass "Missing sku returns 400" || fail "Missing sku should be 400 (got $HTTP_CODE)"

echo ""
echo "--- 8. X-Request-Id Propagation ---"
RID="trace-test-$(date +%s)"
RES=$(curl -s -D - -X POST "$BASE/api/checkout" \
  -H "Content-Type: application/json" \
  -H "X-Request-Id: $RID" \
  -d '{"sku":"SKU-004","quantity":1}')
echo "$RES" | grep -qi "x-request-id: $RID" && pass "X-Request-Id echoed back in response headers" || fail "X-Request-Id not in response headers"
echo "$RES" | grep -q "\"requestId\":\"$RID\"" && pass "X-Request-Id in response body" || fail "X-Request-Id missing from body"

echo ""
echo "--- 9. UI accessible ---"
STATUS=$(curl -s -o /dev/null -w "%{http_code}" "$BASE/")
[ "$STATUS" = "200" ] && pass "UI (/) returns 200" || fail "UI not accessible (got $STATUS)"

echo ""
echo "========================================"
echo "  Results: $PASS passed, $FAIL failed"
echo "========================================"
