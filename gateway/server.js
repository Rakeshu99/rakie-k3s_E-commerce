const express = require('express');
const axios   = require('axios');

const app          = express();
const PORT         = process.env.PORT         || 3000;
const CHECKOUT_URL = process.env.CHECKOUT_URL || 'http://checkout-svc:3001';

app.use(express.json());

/* ---- Health ---- */
app.get('/health', (_req, res) =>
  res.json({ status: 'ok', service: 'gateway', ts: new Date().toISOString() })
);

/* ---- Architecture label ---- */
app.get('/api/arch', (_req, res) =>
  res.json({
    arch: 'Browser → Ingress(Traefik) → gateway-svc → checkout-svc → [pricing-svc, inventory-svc, postgres-svc]',
    services: ['gateway', 'checkout', 'pricing', 'inventory', 'postgres'],
    scaling: 'checkout: KEDA HTTP Add-on, min=0 max=5'
  })
);

/* ---- Ping / timing ---- */
app.get('/api/ping', (req, res) => {
  const rid = req.headers['x-request-id'] || `ping-${Date.now()}`;
  console.log(`[${rid}] GET /api/ping`);
  res.set('X-Request-Id', rid).json({ pong: true, service: 'gateway', ts: Date.now(), requestId: rid });
});

/* ---- Checkout proxy ---- */
app.post('/api/checkout', async (req, res) => {
  const rid = req.headers['x-request-id'] ||
    `req-${Date.now()}-${Math.random().toString(36).substr(2,8)}`;
  console.log(`[${rid}] POST /api/checkout body=${JSON.stringify(req.body)}`);

  try {
    const resp = await axios.post(`${CHECKOUT_URL}/checkout`, req.body, {
      headers: { 'X-Request-Id': rid, 'Content-Type': 'application/json' },
      timeout: 30000   // 30s — allows cold-start of checkout
    });
    res.set('X-Request-Id', rid).status(resp.status).json(resp.data);
  } catch (err) {
    const status = err.response?.status || (err.code === 'ECONNABORTED' ? 504 : 502);
    console.error(`[${rid}] upstream error: ${err.message}`);
    res.status(status).set('X-Request-Id', rid).json({
      error: err.response?.data?.error || 'checkout unavailable',
      detail: err.message,
      requestId: rid
    });
  }
});

/* ---- Simple UI ---- */
app.get('/', (_req, res) => {
  res.send(`<!DOCTYPE html>
<html>
<head>
  <title>Rakie Shop</title>
  <style>
    body{font-family:Arial,sans-serif;max-width:860px;margin:40px auto;padding:20px;background:#f0f2f5}
    h1{color:#2c3e50}
    .card{background:#fff;padding:24px;border-radius:10px;margin:20px 0;box-shadow:0 2px 8px rgba(0,0,0,.1)}
    select,input{padding:8px 12px;margin:6px;border:1px solid #ccc;border-radius:6px;font-size:14px}
    button{background:#2ecc71;color:#fff;padding:10px 22px;border:none;border-radius:6px;cursor:pointer;font-size:14px;margin:4px}
    button:hover{background:#27ae60}
    button.danger{background:#e74c3c} button.danger:hover{background:#c0392b}
    pre{background:#ecf0f1;padding:14px;border-radius:6px;overflow-x:auto;font-size:13px;min-height:60px}
    .ok{color:#27ae60} .err{color:#e74c3c}
    label{font-weight:600;font-size:14px}
    .badge{display:inline-block;padding:3px 10px;border-radius:12px;font-size:12px;background:#3498db;color:#fff;margin-left:8px}
  </style>
</head>
<body>
  <h1>🛒 Rakie E-Commerce <span class="badge">K3s + KEDA</span></h1>

  <div class="card">
    <h2>Checkout</h2>
    <label>SKU:
      <select id="sku">
        <option value="SKU-001">SKU-001 — Laptop Stand  (€29.99, 100 in stock)</option>
        <option value="SKU-002">SKU-002 — USB-C Hub     (€49.99, 5 in stock)</option>
        <option value="SKU-003">SKU-003 — HDMI Cable    (€9.99,  OUT OF STOCK)</option>
        <option value="SKU-004">SKU-004 — Tablet Case   (€99.99, 50 in stock)</option>
        <option value="SKU-005">SKU-005 — Webcam Cover  (€14.99, 200 in stock)</option>
      </select>
    </label>
    <label>Qty: <input type="number" id="qty" value="1" min="1" max="10" style="width:65px"></label>
    <button onclick="doCheckout()">✅ Place Order</button>
    <pre id="result">Result will appear here…</pre>
  </div>

  <div class="card">
    <h2>System Checks</h2>
    <button onclick="doPing()">🏓 Ping</button>
    <button onclick="getArch()">🏗 Architecture</button>
    <pre id="sys">Result will appear here…</pre>
  </div>

<script>
async function doCheckout(){
  const sku=document.getElementById('sku').value;
  const qty=parseInt(document.getElementById('qty').value);
  const rid='ui-'+Date.now();
  document.getElementById('result').textContent='⏳ Loading…';
  document.getElementById('result').className='';
  try{
    const r=await fetch('/api/checkout',{
      method:'POST',
      headers:{'Content-Type':'application/json','X-Request-Id':rid},
      body:JSON.stringify({sku,quantity:qty})
    });
    const d=await r.json();
    document.getElementById('result').textContent=JSON.stringify(d,null,2);
    document.getElementById('result').className=r.ok?'ok':'err';
  }catch(e){
    document.getElementById('result').textContent='Error: '+e.message;
    document.getElementById('result').className='err';
  }
}
async function doPing(){
  const r=await fetch('/api/ping');
  const d=await r.json();
  document.getElementById('sys').textContent=JSON.stringify(d,null,2);
}
async function getArch(){
  const r=await fetch('/api/arch');
  const d=await r.json();
  document.getElementById('sys').textContent=JSON.stringify(d,null,2);
}
</script>
</body></html>`);
});

app.listen(PORT, () => console.log(`gateway listening on ${PORT}`));
