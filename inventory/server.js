const express = require('express');
const app  = express();
const PORT = process.env.PORT || 3003;

app.use(express.json());

const INVENTORY = {
  'SKU-001': 100,
  'SKU-002':   5,
  'SKU-003':   0,   // intentionally out-of-stock
  'SKU-004':  50,
  'SKU-005': 200
};

app.get('/health', (_req, res) =>
  res.json({ status: 'ok', service: 'inventory' })
);

app.get('/stock/:sku', (req, res) => {
  const rid = req.headers['x-request-id'] || 'unknown';
  const { sku } = req.params;
  console.log(`[${rid}] GET /stock/${sku}`);

  if (!(sku in INVENTORY))
    return res.status(404).set('X-Request-Id', rid).json({ error: 'SKU not found', sku, requestId: rid });

  const stock = INVENTORY[sku];
  res.set('X-Request-Id', rid).json({ sku, stock, inStock: stock > 0, requestId: rid });
});

app.listen(PORT, () => console.log(`inventory listening on ${PORT}`));
