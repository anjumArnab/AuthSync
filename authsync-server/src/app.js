const express = require('express');
const cors = require('cors');
const helmet = require('helmet');
const rateLimit = require('express-rate-limit');
const healthRoutes = require('./routes/health');
const apiRoutes = require('./routes/api');
const { notFound, errorHandler } = require('./middleware/errorHandlers');

/**
 * CORS_ORIGINS is a comma-separated allow-list. Native mobile clients send no
 * Origin header and are unaffected. When unset, any origin is allowed outside
 * production (handy for Flutter web on localhost) and none in production.
 */
function corsOptions() {
  const list = (process.env.CORS_ORIGINS || '')
    .split(',')
    .map((o) => o.trim())
    .filter(Boolean);

  if (list.length > 0) return { origin: list, credentials: true };
  return { origin: process.env.NODE_ENV !== 'production', credentials: true };
}

function createApp() {
  const app = express();

  app.use(helmet());
  app.use(cors(corsOptions()));
  app.use(express.json({ limit: '10mb' }));

  app.use(
    '/api/',
    rateLimit({
      windowMs: 15 * 60 * 1000, // 15 minutes
      max: 100, // per IP per window
      message: 'Too many requests from this IP, please try again later.',
    })
  );

  app.use('/health', healthRoutes);
  app.use('/api', apiRoutes);

  app.use(notFound);
  app.use(errorHandler);

  return app;
}

module.exports = { createApp };
