#!/bin/bash
# ============================================================
# Scale Watch — Visual evidence of scale-from-zero
# Run this in a SECOND terminal while sending traffic
# ============================================================
NS="rakie"

echo "========================================"
echo "  Scale Watch — Real-time Pod Monitor"
echo "========================================"
echo ""
echo "  Instructions:"
echo "  1. Run this script in Terminal 1"
echo "  2. In Terminal 2 run:"
echo "     kubectl scale deployment/checkout -n rakie --replicas=0"
echo "     sleep 5"
echo "     curl -X POST http://localhost:80/api/checkout \\"
echo "       -H 'Content-Type: application/json' \\"
echo "       -d '{\"sku\":\"SKU-001\",\"quantity\":1}'"
echo ""
echo "  You will see: 0 pods → pod Pending → pod Running"
echo ""
echo "  Watching pods every 2s (Ctrl+C to stop):"
echo ""

kubectl get pods -n $NS -l app=checkout -w &
WATCH_PID=$!

# Also show deployment status changes
while true; do
  READY=$(kubectl get deployment checkout -n $NS -o jsonpath='{.status.readyReplicas}' 2>/dev/null || echo "0")
  DESIRED=$(kubectl get deployment checkout -n $NS -o jsonpath='{.spec.replicas}' 2>/dev/null || echo "?")
  echo "  [$(date +%H:%M:%S)] checkout replicas: ${READY:-0}/${DESIRED} ready"
  sleep 3
done &
STATUS_PID=$!

trap "kill $WATCH_PID $STATUS_PID 2>/dev/null; exit 0" INT
wait
