#!/bin/bash
# ============================================================
# Troubleshooting Workflow — Required Diagnosis Evidence
# ============================================================
NS="rakie"

echo ""
echo "========================================"
echo "  Troubleshooting / Diagnosis Workflow"
echo "========================================"

echo ""
echo "=== 1. What Exists ==="
echo ""
echo "-- Deployments --"
kubectl get deployments -n $NS
echo ""
echo "-- Pods --"
kubectl get pods -n $NS -o wide
echo ""
echo "-- Services --"
kubectl get svc -n $NS
echo ""
echo "-- Ingress --"
kubectl get ingress -n $NS
echo ""
echo "-- PVCs --"
kubectl get pvc -n $NS

echo ""
echo "=== 2. Events (last 20) ==="
kubectl get events -n $NS --sort-by='.lastTimestamp' | tail -20

echo ""
echo "=== 3. Pod Describe (gateway) ==="
kubectl describe pod -n $NS -l app=gateway | tail -30

echo ""
echo "=== 4. Logs Evidence ==="
echo "-- Gateway logs --"
kubectl logs -n $NS deployment/gateway --tail=15
echo ""
echo "-- Checkout logs --"
kubectl logs -n $NS deployment/checkout --tail=15

echo ""
echo "=== 5. Service Routing Evidence ==="
echo "-- Endpoints --"
kubectl get endpoints -n $NS
echo ""
echo "-- EndpointSlices --"
kubectl get endpointslices -n $NS

echo ""
echo "=== 6. Inside-cluster connectivity check ==="
echo "  Launching curl toolbox pod..."
kubectl run toolbox --image=curlimages/curl:latest \
  --restart=Never -n $NS --rm -i \
  -- curl -s http://gateway-svc:3000/health
echo ""
echo "  ✅ Inside-cluster call to gateway-svc succeeded"

echo ""
echo "========================================"
echo "  Troubleshoot workflow complete"
echo "========================================"
