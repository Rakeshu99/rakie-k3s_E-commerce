const express = require('express');
const app  = express();
const PORT = process.env.PORT || 3002;

app.use(express.json());

const PRICES = {
  'SKU-001': 29.99,
  'SKU-002': 49.99,
  'SKU-003':  9.99,
  'SKU-004': 99.99,
  'SKU-005': 14.99
};

app.get('/health', (_req, res) =>
  res.json({ status: 'ok', service: 'pricing' })
);

app.post('/price', (req, res) => {
  const rid = req.headers['x-request-id'] || 'unknown';
  const { sku } = req.body;
  console.log(`[${rid}] POST /price sku=${sku}`);

  if (!sku)
    return res.status(400).set('X-Request-Id', rid).json({ error: 'sku required', requestId: rid });

  const price = PRICES[sku];
  if (price === undefined)
    return res.status(404).set('X-Request-Id', rid).json({ error: 'SKU not found', sku, requestId: rid });

  res.set('X-Request-Id', rid).json({ sku, price, currency: 'EUR', requestId: rid });
});

app.listen(PORT, () => console.log(`pricing listening on ${PORT}`));
