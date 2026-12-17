require('dotenv').config();

const path = require('path');

const required = ['DATABASE_URL', 'JWT_SECRET'];
const missing = required.filter((key) => !process.env[key]);
if (missing.length > 0) {
  throw new Error(`Missing required environment variables: ${missing.join(', ')}`);
}

const env = process.env.NODE_ENV || 'development';
if (env === 'production' && process.env.JWT_SECRET.length < 32) {
  throw new Error('JWT_SECRET must be at least 32 characters in production');
}

const positiveInt = (value, fallback) => {
  const parsed = Number.parseInt(value, 10);
  return Number.isFinite(parsed) && parsed > 0 ? parsed : fallback;
};

const parseList = (value, fallback) => {
  const items = (value || '')
    .split(',')
    .map((item) => item.trim())
    .filter(Boolean);
  return items.length > 0 ? items : fallback;
};

const corsOrigins = parseList(process.env.CORS_ORIGIN, ['*']);
const webauthnOrigins = parseList(process.env.WEBAUTHN_ORIGIN, [
  'http://localhost:3000',
]);
const webauthnRpID = process.env.WEBAUTHN_RP_ID || 'localhost';

// WebAuthn binds credentials to an RP ID and an exact origin (scheme + host + port).
// A mismatch here makes every registration/authentication fail in the browser.
for (const origin of webauthnOrigins) {
  let hostname;
  try {
    hostname = new URL(origin).hostname;
  } catch {
    throw new Error(`Invalid WEBAUTHN_ORIGIN: ${origin} is not an absolute URL`);
  }
  if (hostname !== webauthnRpID && !hostname.endsWith(`.${webauthnRpID}`)) {
    throw new Error(
      `WEBAUTHN_ORIGIN (${origin}) does not match WEBAUTHN_RP_ID (${webauthnRpID})`
    );
  }
}

if (env === 'production' && corsOrigins.includes('*')) {
  throw new Error('CORS_ORIGIN must be an explicit allowlist in production');
}

// Allowlisted origins are checked per request; a bare '*' keeps the dev default simple.
const corsOrigin = (origin, callback) => {
  if (!origin || corsOrigins.includes('*') || corsOrigins.includes(origin)) {
    return callback(null, true);
  }
  return callback(null, false);
};

module.exports = {
  env,
  isTest: env === 'test',
  port: positiveInt(process.env.PORT, 3000),
  databaseUrl: process.env.DATABASE_URL,
  jwt: {
    secret: process.env.JWT_SECRET,
    expiresIn: process.env.JWT_EXPIRES_IN || '7d',
  },
  corsOrigins,
  corsOrigin,
  webauthn: {
    rpID: webauthnRpID,
    rpName: process.env.WEBAUTHN_RP_NAME || 'StockFlow',
    origins: webauthnOrigins,
    challengeTtlMs: positiveInt(
      process.env.WEBAUTHN_CHALLENGE_TTL_MS,
      5 * 60 * 1000
    ),
    requireUserVerification:
      process.env.WEBAUTHN_REQUIRE_USER_VERIFICATION === 'true',
  },
  uploadDir: process.env.UPLOAD_DIR
    ? path.resolve(process.env.UPLOAD_DIR)
    : path.join(__dirname, '..', '..', 'uploads'),
  maxAvatarBytes: positiveInt(process.env.MAX_AVATAR_BYTES, 2 * 1024 * 1024),
  rateLimit: {
    windowMs: positiveInt(process.env.RATE_LIMIT_WINDOW_MS, 15 * 60 * 1000),
    max: positiveInt(process.env.RATE_LIMIT_MAX, 100),
    authMax: positiveInt(process.env.AUTH_RATE_LIMIT_MAX, 10),
  },
};
