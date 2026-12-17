const os = require('os');
const path = require('path');

process.env.DOTENV_CONFIG_QUIET = 'true';
process.env.NODE_ENV = 'test';
process.env.DATABASE_URL = 'file:./test.db';
process.env.CORS_ORIGIN = 'http://localhost:3000';
process.env.JWT_SECRET = 'test-only-secret-with-at-least-32-characters';
process.env.JWT_EXPIRES_IN = '1h';
process.env.WEBAUTHN_RP_ID = 'localhost';
process.env.WEBAUTHN_ORIGIN = 'http://localhost:3000';
process.env.WEBAUTHN_RP_NAME = 'StockFlow';
process.env.UPLOAD_DIR = path.join(os.tmpdir(), 'inventory-api-test-uploads');
