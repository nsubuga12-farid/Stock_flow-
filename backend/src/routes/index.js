const express = require('express');
const authRoutes = require('./auth.routes');
const productRoutes = require('./product.routes');
const movementRoutes = require('./movement.routes');
const userRoutes = require('./user.routes');

const router = express.Router();

router.use('/auth', authRoutes);
router.use('/products', productRoutes);
router.use('/movements', movementRoutes);
router.use('/users', userRoutes);

module.exports = router;
