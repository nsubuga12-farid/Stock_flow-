const express = require('express');
const {
  protect,
  requireAdmin,
} = require('../middleware/auth.middleware');
const { validate } = require('../middleware/validate.middleware');
const {
  uploadProductImage: parseProductImage,
} = require('../middleware/upload.middleware');
const {
  createProductSchema,
  updateProductSchema,
  listProductsSchema,
  productIdSchema,
  scanProductSchema,
} = require('../validators/product.validator');
const productController = require('../controllers/product.controller');

const router = express.Router();

// Every product route requires a valid JWT.
router.use(protect);

// Read/scan: available to all authenticated users.
router.get('/', validate(listProductsSchema), productController.list);
router.get('/scan/:barcode', validate(scanProductSchema), productController.scan);
router.get('/:id', validate(productIdSchema), productController.getById);

// Writes and image uploads: ADMIN only.
router.post('/images', requireAdmin, parseProductImage, productController.uploadImageOnly);
router.post('/', requireAdmin, validate(createProductSchema), productController.create);
router.patch('/:id', requireAdmin, validate(updateProductSchema), productController.update);
router.delete('/:id', requireAdmin, validate(productIdSchema), productController.remove);
router.post(
  '/:id/image',
  requireAdmin,
  validate(productIdSchema),
  parseProductImage,
  productController.uploadImage
);

module.exports = router;
