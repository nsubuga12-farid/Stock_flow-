const { rateLimit } = require('express-rate-limit');
const config = require('../config');

const message = {
  success: false,
  error: {
    code: 'RATE_LIMITED',
    message: 'Too many requests. Please try again later.',
  },
};

const base = {
  windowMs: config.rateLimit.windowMs,
  standardHeaders: 'draft-7',
  legacyHeaders: false,
  skip: () => config.isTest,
  message,
};

const apiLimiter = rateLimit({ ...base, limit: config.rateLimit.max });

const authLimiter = rateLimit({
  ...base,
  limit: config.rateLimit.authMax,
  skipSuccessfulRequests: true,
});

module.exports = { apiLimiter, authLimiter };
