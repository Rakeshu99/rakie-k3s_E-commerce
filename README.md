# 🛒 Rakie — Cloud-Native E-Commerce Platform on Kubernetes (K3s)

> **Enterprise Architecture Design — CA1**  
> TU Dublin · MSc DevOps 2025/2026 · Rakesh Uday Kumar (A00047386)  
> Platform: K3s v1.34.6 · Ubuntu 24 LTS · VirtualBox  
> Namespace: `rakie` · 5 Node.js microservices + PostgreSQL  
> CA2 (Security Hardening): [rakie-k3s-security2](https://github.com/Rakeshu99/rakie-k3s-security2)

---

## Platform Overview

Rakie is a containerised e-commerce checkout system deployed on a single-node K3s cluster. Five services handle the complete checkout flow — from HTTP entry through to database persistence — with KEDA HTTP-based autoscaling on the checkout service.

```
External User (HTTP)
       │
  Traefik Ingress (NodePort 30080)
       │
  Gateway (port 3000) ── always-on entry point
       │
  Checkout (port 3001) ── KEDA HTTP autoscaling (0→N replicas)
    │         │         │
 Pricing   Inventory  PostgreSQL
 (3002)    (3003)     (5432, PVC)
```

---

## Services

| Service | Port | Language | Purpose |
|---|---|---|---|
| Gateway | 3000 | Node.js + NGINX | Always-on entry point; routes to checkout |
| Checkout | 3001 | Node.js | Orchestrates pricing + inventory; sole DB writer |
| Pricing | 3002 | Node.js | Read-only product pricing lookup |
| Inventory | 3003 | Node.js | Read-only stock availability check |
| PostgreSQL | 5432 | postgres:15-alpine | Persistent storage with PVC |

---

## Key Features

- **KEDA HTTP Add-on** — checkout scales from 0 to N replicas on real HTTP traffic (corrected from CA1 cron trigger in CA2)
- **Traefik ingress** — single entry point on NodePort 30080
- **PostgreSQL persistence** — PVC-backed storage survives pod restarts
- **Health endpoints** — `/health` on every service for readiness probes
- **Structured checkout flow** — gateway → checkout → pricing + inventory (parallel) → postgres

---

## Deployment Commands

```bash
# Apply all K8s manifests
kubectl apply -f k8s/

# Verify all 5 pods running
kubectl get pods -n rakie

# Test end-to-end checkout
curl -s -X POST http://localhost:30080/api/checkout \
  -H "Content-Type: application/json" \
  -d '{"sku":"SKU-001","qty":1}'
# Returns: {"status":"confirmed","orderId":1,"sku":"SKU-001"}

# Check KEDA scaling
kubectl get scaledobjects -n rakie
kubectl get pods -n rakie -w

# View gateway logs
kubectl logs -n rakie deployment/gateway --tail=10

# View checkout logs  
kubectl logs -n rakie deployment/checkout --tail=10
```

---

## Repository Structure

```
rakie-k3s_E-commerce/
├── gateway/
│   ├── Dockerfile
│   └── server.js          ← NGINX + Node.js entry point
├── checkout/
│   ├── Dockerfile
│   └── server.js          ← Checkout orchestration + DB writer
├── pricing/
│   ├── Dockerfile
│   └── server.js          ← Product pricing service
├── inventory/
│   ├── Dockerfile
│   └── server.js          ← Stock availability service
├── k8s/
│   ├── deployments/       ← K8s Deployment manifests
│   ├── services/          ← K8s Service manifests
│   ├── ingress/           ← Traefik IngressRoute
│   ├── keda/              ← KEDA HTTPScaledObject
│   └── postgres/          ← StatefulSet + PVC
└── tests/                 ← Integration tests
```

---

## CA1 → CA2 Progression

This repo (CA1) covers platform deployment. The CA2 repo adds full security hardening:

| CA1 | CA2 |
|---|---|
| Platform deployed | 6 security weaknesses identified |
| KEDA autoscaling | NetworkPolicy: flat trust → least-privilege |
| Basic health endpoints | securityContext hardened |
| PostgreSQL persistence | CVE remediation (CRITICAL: 0) |
| | Prometheus + Grafana observability |
| | Container penetration testing |

**CA2 repo:** [rakie-k3s-security2](https://github.com/Rakeshu99/rakie-k3s-security2)

---

## Platform Specs

| Component | Detail |
|---|---|
| Kubernetes | K3s v1.34.6 |
| OS | Ubuntu 24 LTS |
| Virtualisation | VirtualBox |
| Runtime | containerd (via K3s) |
| Ingress | Traefik v2 |
| Autoscaling | KEDA HTTP Add-on |
| Database | PostgreSQL 15 (Alpine) |
| Language | Node.js 20 (Alpine) |

---

## Author

**Rakesh Uday Kumar** · [GitHub @Rakeshu99](https://github.com/Rakeshu99)  
MSc Cloud & DevOps · TU Dublin · 2025/2026  
Open to **DevOps**, **Platform Engineering**, and **DevSecOps** roles
