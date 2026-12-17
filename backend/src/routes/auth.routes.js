const express = require('express');
const { registerSchema, loginSchema } = require('../validators/auth.validator');
const { validate } = require('../middleware/validate.middleware');
const { authLimiter } = require('../middleware/rateLimit.middleware');
const { protect } = require('../middleware/auth.middleware');
const { registerUser, loginUser, me } = require('../controllers/auth.controller');
const webauthnRoutes = require('./webauthn.routes');

const router = express.Router();

router.post('/register', authLimiter, validate(registerSchema), registerUser);
router.post('/login', authLimiter, validate(loginSchema), loginUser);
router.get('/me', protect, me);
router.use('/webauthn', webauthnRoutes);

module.exports = router;
