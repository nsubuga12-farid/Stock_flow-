const express = require('express');
const { protect } = require('../middleware/auth.middleware');
const { validate } = require('../middleware/validate.middleware');
const {
  createMovementSchema,
  listMovementsSchema,
  movementIdSchema,
} = require('../validators/movement.validator');
const movementController = require('../controllers/movement.controller');

const router = express.Router();

router.use(protect);

router.get('/', validate(listMovementsSchema), movementController.list);
router.post('/', validate(createMovementSchema), movementController.create);
router.get('/:id', validate(movementIdSchema), movementController.getById);

module.exports = router;
