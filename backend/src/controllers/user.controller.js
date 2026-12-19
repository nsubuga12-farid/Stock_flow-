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

// Admin-only role management used by the Settings -> Manage Users dialog.
// An admin may not change their own role so a team is never locked out of its
// administrative account by accident.
const updateUserRole = asyncHandler(async (req, res) => {
  const { id } = req.validated.params;
  const { role } = req.validated.body;

  if (id === req.user.id) {
    throw ApiError.badRequest(
      'You cannot change your own role',
      'SELF_ROLE_CHANGE'
    );
  }

  const existing = await prisma.user.findUnique({
    where: { id },
    select: { id: true },
  });
  if (!existing) {
    throw ApiError.notFound('User not found', 'USER_NOT_FOUND');
  }

  const user = await prisma.user.update({
    where: { id },
    data: { role },
    select: publicUserSelect,
  });

  res.status(200).json({ success: true, data: { user } });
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

module.exports = { listUsers, updateUserRole, uploadAvatar, deleteAvatar };
