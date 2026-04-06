const express = require('express');
const axios   = require('axios');
const { Pool } = require('pg');

const app          = express();
const PORT         = process.env.PORT         || 3001;
const PRICING_URL  = process.env.PRICING_URL  || 'http://pricing-svc:3002';
const INVENTORY_URL= process.env.INVENTORY_URL|| 'http://inventory-svc:3003';
const TIMEOUT_MS   = parseInt(process.env.TIMEOUT_MS || '5000');

app.use(express.json());

/* ---- PostgreSQL pool ---- */
const pool = new Pool({
  host:     process.env.DB_HOST     || 'postgres-svc',
  port:     parseInt(process.env.DB_PORT || '5432'),
  database: process.env.DB_NAME     || 'rakie',
  user:     process.env.DB_USER     || 'rakie',
  password: process.env.DB_PASSWORD || 'changeme',
  connectionTimeoutMillis: 5000,
});

async function initDB() {
  try {
    await pool.query(`
      CREATE TABLE IF NOT EXISTS orders (
        id         SERIAL PRIMARY KEY,
        request_id VARCHAR(255) NOT NULL,
        sku        VARCHAR(100) NOT NULL,
        quantity   INTEGER      NOT NULL,
        unit_price DECIMAL(10,2),
        total_price DECIMAL(10,2),
        status     VARCHAR(50)  NOT NULL,
        created_at TIMESTAMPTZ  DEFAULT NOW()
      )
    `);
    console.log('DB ready — orders table exists');
  } catch (err) {
    console.error('DB init error:', err.message);
  }
}
initDB();

/* ---- Health ---- */
app.get('/health', async (_req, res) => {
  try {
    await pool.query('SELECT 1');
    res.json({ status: 'ok', service: 'checkout', db: 'connected' });
  } catch {
    res.status(503).json({ status: 'degraded', service: 'checkout', db: 'disconnected' });
  }
});

/* ---- Main checkout ---- */
app.post('/checkout', async (req, res) => {
  const rid = req.headers['x-request-id'] || `co-${Date.now()}`;
  const { sku, quantity = 1 } = req.body;

  console.log(`[${rid}] POST /checkout sku=${sku} quantity=${quantity}`);

  if (!sku)
    return res.status(400).set('X-Request-Id', rid).json({ error: 'sku is required', requestId: rid });
  if (quantity < 1 || quantity > 100)
    return res.status(400).set('X-Request-Id', rid).json({ error: 'quantity must be 1-100', requestId: rid });

  const headers = { 'X-Request-Id': rid };

  try {
    /* -- Pricing -- */
    console.log(`[${rid}] → pricing-svc GET price for ${sku}`);
    const priceResp = await axios.post(`${PRICING_URL}/price`, { sku }, { headers, timeout: TIMEOUT_MS });
    const { price } = priceResp.data;
    console.log(`[${rid}] ← pricing-svc price=${price}`);

    /* -- Inventory -- */
    console.log(`[${rid}] → inventory-svc GET stock for ${sku}`);
    const invResp = await axios.get(`${INVENTORY_URL}/stock/${sku}`, { headers, timeout: TIMEOUT_MS });
    const { inStock, stock } = invResp.data;
    console.log(`[${rid}] ← inventory-svc inStock=${inStock} stock=${stock}`);

    /* -- Out of stock -- */
    if (!inStock || stock < quantity) {
      await pool.query(
        'INSERT INTO orders(request_id,sku,quantity,unit_price,total_price,status) VALUES($1,$2,$3,$4,$5,$6)',
        [rid, sku, quantity, price, 0, 'out_of_stock']
      );
      return res.status(409).set('X-Request-Id', rid).json({
        error: 'insufficient stock', sku, requested: quantity, available: stock, requestId: rid
      });
    }

    const total = parseFloat((price * quantity).toFixed(2));
    const dbResult = await pool.query(
      'INSERT INTO orders(request_id,sku,quantity,unit_price,total_price,status) VALUES($1,$2,$3,$4,$5,$6) RETURNING id',
      [rid, sku, quantity, price, total, 'confirmed']
    );
    const orderId = dbResult.rows[0].id;

    console.log(`[${rid}] ✅ order confirmed id=${orderId} total=${total}`);
    res.set('X-Request-Id', rid).json({
      status: 'confirmed', orderId, sku, quantity,
      unitPrice: price, total, requestId: rid
    });

  } catch (err) {
    console.error(`[${rid}] ❌ error: ${err.message}`);
    let status  = 502;
    let message = 'dependency error';

    if (err.code === 'ECONNABORTED' || err.code === 'ETIMEDOUT') {
      status = 504; message = `dependency timeout after ${TIMEOUT_MS}ms`;
    } else if (err.response?.status === 404) {
      status = 404; message = err.response.data?.error || 'SKU not found';
    } else if (err.code === 'ECONNREFUSED') {
      status = 503; message = 'dependency service unavailable';
    }

    try {
      await pool.query(
        'INSERT INTO orders(request_id,sku,quantity,unit_price,total_price,status) VALUES($1,$2,$3,$4,$5,$6)',
        [rid, sku || 'unknown', quantity, 0, 0, 'failed']
      );
    } catch { /* best-effort */ }

    res.status(status).set('X-Request-Id', rid).json({
      error: message, detail: err.message, requestId: rid
    });
  }
});

/* ---- View orders (persistence check) ---- */
app.get('/orders', async (_req, res) => {
  try {
    const r = await pool.query('SELECT * FROM orders ORDER BY created_at DESC LIMIT 30');
    res.json({ orders: r.rows, count: r.rowCount });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

app.listen(PORT, () => console.log(`checkout listening on ${PORT}`));
