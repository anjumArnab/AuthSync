const express = require('express');

const router = express.Router();

router.get('/', (req, res) => {
  res.json({
    status: 'OK',
    timestamp: new Date().toISOString(),
    service: 'Firebase Multi-Account Server',
  });
});

module.exports = router;
