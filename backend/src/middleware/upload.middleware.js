const fs = require('fs');
const path = require('path');
const crypto = require('crypto');
const multer = require('multer');
const config = require('../config');
const ApiError = require('../utils/ApiError');

const extensions = {
  'image/jpeg': '.jpg',
  'image/png': '.png',
  'image/webp': '.webp',
};

fs.mkdirSync(config.uploadDir, { recursive: true });

const storage = multer.diskStorage({
  destination: (_req, _file, cb) => cb(null, config.uploadDir),
  filename: (req, file, cb) => {
    const extension = extensions[file.mimetype];
    const kind = file.fieldname === 'image' ? 'product' : 'avatar';
    cb(null, `${req.user.id}-${kind}-${crypto.randomUUID()}${extension}`);
  },
});

const upload = multer({
  storage,
  limits: { fileSize: config.maxAvatarBytes, files: 1 },
  fileFilter: (_req, file, cb) => {
    if (!extensions[file.mimetype]) {
      return cb(
        ApiError.badRequest(
          'Only JPEG, PNG and WebP images are allowed',
          'INVALID_FILE_TYPE'
        )
      );
    }
    cb(null, true);
  },
});

const uploadAvatar = upload.single('avatar');
const uploadProductImage = upload.single('image');

const removeStoredFile = (url) => {
  if (!url || !url.startsWith('/uploads/')) return;
  const filename = path.basename(url);
  if (!filename || filename.includes('..')) return;
  fs.rmSync(path.join(config.uploadDir, filename), { force: true });
};

// Generic alias used for both avatars and product images.
const removeUploadedFile = removeStoredFile;

module.exports = {
  uploadAvatar,
  uploadProductImage,
  removeStoredFile,
  removeUploadedFile,
};
