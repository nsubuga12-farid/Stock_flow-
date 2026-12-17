const express = require('express');
const { protect, requireAdmin } = require('../middleware/auth.middleware');
const { uploadAvatar: parseAvatar } = require('../middleware/upload.middleware');
const {
  listUsers,
  uploadAvatar,
  deleteAvatar,
} = require('../controllers/user.controller');

const router = express.Router();

router.use(protect);

router.get('/', requireAdmin, listUsers);
router.post('/me/avatar', parseAvatar, uploadAvatar);
router.delete('/me/avatar', deleteAvatar);

module.exports = router;
