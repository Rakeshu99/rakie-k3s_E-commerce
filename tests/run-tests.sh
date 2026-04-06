#!/bin/bash
BASE="http://localhost:80"
PASS=0; FAIL=0
pass() { echo "  ✅ PASS: $1"; ((PASS++)); }
fail() { echo "  ❌ FAIL: $1"; ((FAIL++)); }
echo "========================================"
echo "  Rakie Functional Tests"
echo "========================================"
echo ""
echo "--- 1. Health Checks ---"
STATUS=$(curl -s -o /dev/null -w "%{http_code}" $BASE/health)
[ "$STATUS" = "200" ] && pass "Gateway /health returns 200" || fail "Gateway /health (got $STATUS)"
echo ""
echo "--- 2. Ping ---"
RES=$(curl -s "$BASE/api/ping")
echo "$RES" | grep -q '"pong":true' && pass "ping returns pong" || fail "ping response malformed"
echo ""
echo "--- 3. Architecture ---"
RES=$(curl -s "$BASE/api/arch")
echo "$RES" | grep -q '"arch"' && pass "/api/arch returns architecture" || fail "/api/arch failed"
echo ""
echo "--- 4. Happy Path ---"
RES=$(curl -s -X POST "$BASE/api/checkout" -H "Content-Type: application/json" -H "X-Request-Id: test-happy-001" -d '{"sku":"SKU-001","quantity":1}')
echo "$RES" | grep -q '"status":"confirmed"' && pass "Happy path confirmed" || fail "Happy path failed"
echo ""
echo "--- 5. Out-of-stock 409 ---"
RES=$(curl -s -w "\n%{http_code}" -X POST "$BASE/api/checkout" -H "Content-Type: application/json" -H "X-Request-Id: test-oos-001" -d '{"sku":"SKU-003","quantity":1}')
CODE=$(echo "$RES" | tail -1)
BODY=$(echo "$RES" | head -1)
[ "$CODE" = "409" ] && pass "Out-of-stock returns 409" || fail "Out-of-stock got $CODE"
echo "$BODY" | grep -q '"error"' && pass "Out-of-stock error message" || fail "No error message"
echo ""
echo "--- 6. Invalid SKU 404 ---"
RES=$(curl -s -w "\n%{http_code}" -X POST "$BASE/api/checkout" -H "Content-Type: application/json" -H "X-Request-Id: test-invalid-001" -d '{"sku":"SKU-INVALID","quantity":1}')
CODE=$(echo "$RES" | tail -1)
[ "$CODE" = "404" ] && pass "Invalid SKU returns 404" || fail "Invalid SKU got $CODE"
echo ""
echo "--- 7. Missing SKU 400 ---"
CODE=$(curl -s -o /dev/null -w "%{http_code}" -X POST "$BASE/api/checkout" -H "Content-Type: application/json" -d '{"quantity":1}')
[ "$CODE" = "400" ] && pass "Missing sku returns 400" || fail "Missing sku got $CODE"
echo ""
echo "--- 8. X-Request-Id ---"
RID="trace-$(date +%s)"
HEADERS=$(curl -s -D - -X POST "$BASE/api/checkout" -H "Content-Type: application/json" -H "X-Request-Id: $RID" -d '{"sku":"SKU-004","quantity":1}' -o /dev/null)
echo "$HEADERS" | grep -qi "x-request-id: $RID" && pass "X-Request-Id in headers" || fail "X-Request-Id header missing"
BODY=$(curl -s -X POST "$BASE/api/checkout" -H "Content-Type: application/json" -H "X-Request-Id: $RID" -d '{"sku":"SKU-004","quantity":1}')
echo "$BODY" | grep -q "\"requestId\":\"$RID\"" && pass "X-Request-Id in body" || fail "X-Request-Id body missing"
echo ""
echo "--- 9. UI accessible ---"
STATUS=$(curl -s -o /dev/null -w "%{http_code}" "$BASE/")
[ "$STATUS" = "200" ] && pass "UI returns 200" || fail "UI returned $STATUS"
echo ""
echo "========================================"
echo "  Results: $PASS passed, $FAIL failed"
echo "========================================"
