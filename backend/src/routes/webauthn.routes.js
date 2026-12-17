const express = require('express');
const { protect } = require('../middleware/auth.middleware');
const { validate } = require('../middleware/validate.middleware');
const { authLimiter } = require('../middleware/rateLimit.middleware');
const {
  registrationVerifySchema,
  authenticationOptionsSchema,
  authenticationVerifySchema,
} = require('../validators/webauthn.validator');
const {
  registerOptions,
  registerVerify,
  loginOptions,
  loginVerify,
} = require('../controllers/webauthn.controller');

const router = express.Router();

// Registration requires an existing session: passkeys are added to a password-created account.
router.get('/register/options', authLimiter, protect, registerOptions);
router.post(
  '/register/verify',
  authLimiter,
  protect,
  validate(registrationVerifySchema),
  registerVerify
);

// Login is public and supports both discoverable passkeys and email-scoped credentials.
router.get(
  '/login/options',
  authLimiter,
  validate(authenticationOptionsSchema),
  loginOptions
);
router.post(
  '/login/verify',
  authLimiter,
  validate(authenticationVerifySchema),
  loginVerify
);

module.exports = router;
