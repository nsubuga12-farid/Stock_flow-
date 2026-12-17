const fs = require('fs');
const prisma = require('../config/database');
const ApiError = require('../utils/ApiError');
const asyncHandler = require('../utils/asyncHandler');
const { publicUserSelect } = require('../services/auth.service');
const { removeStoredFile } = require('../middleware/upload.middleware');

// Admin-only team listing used by the StockFlow admin dashboard.
const listUsers = asyncHandler(async (_req, res) => {
  const users = await prisma.user.findMany({
    select: publicUserSelect,
    orderBy: { createdAt: 'desc' },
  });
  res.status(200).json({ success: true, data: { users } });
});

const uploadAvatar = asyncHandler(async (req, res) => {
  if (!req.file) {
    throw ApiError.badRequest(
      'An avatar image is required in the "avatar" form field',
      'NO_FILE'
    );
  }

  const previous = await prisma.user.findUnique({
    where: { id: req.user.id },
    select: { avatarUrl: true },
  });
  const avatarUrl = `/uploads/${req.file.filename}`;

  try {
    const user = await prisma.user.update({
      where: { id: req.user.id },
      data: { avatarUrl },
      select: publicUserSelect,
    });

    if (previous.avatarUrl && previous.avatarUrl !== avatarUrl) {
      removeStoredFile(previous.avatarUrl);
    }

    res.status(200).json({ success: true, data: { user } });
  } catch (error) {
    fs.rmSync(req.file.path, { force: true });
    throw error;
  }
});

const deleteAvatar = asyncHandler(async (req, res) => {
  const previous = await prisma.user.findUnique({
    where: { id: req.user.id },
    select: { avatarUrl: true },
  });

  const user = await prisma.user.update({
    where: { id: req.user.id },
    data: { avatarUrl: null },
    select: publicUserSelect,
  });

  removeStoredFile(previous.avatarUrl);

  res.status(200).json({ success: true, data: { user } });
});

module.exports = { listUsers, uploadAvatar, deleteAvatar };
