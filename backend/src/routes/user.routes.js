const express = require('express');
const { protect, requireAdmin } = require('../middleware/auth.middleware');
const { validate } = require('../middleware/validate.middleware');
const { uploadAvatar: parseAvatar } = require('../middleware/upload.middleware');
const { updateRoleSchema } = require('../validators/user.validator');
const {
  listUsers,
  updateUserRole,
  uploadAvatar,
  deleteAvatar,
} = require('../controllers/user.controller');

const router = express.Router();

router.use(protect);

router.get('/', requireAdmin, listUsers);
router.put(
  '/:id/role',
  requireAdmin,
  validate(updateRoleSchema),
  updateUserRole
);
router.post('/me/avatar', parseAvatar, uploadAvatar);
router.delete('/me/avatar', deleteAvatar);

module.exports = router;
