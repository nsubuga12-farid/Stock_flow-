const bcrypt = require('bcrypt');
const prisma = require('../config/database');
const ApiError = require('../utils/ApiError');
const { hashPassword, comparePassword } = require('../utils/password');
const { signToken } = require('../utils/jwt');

const publicUserSelect = {
  id: true,
  name: true,
  email: true,
  role: true,
  avatarUrl: true,
  createdAt: true,
};

const DUMMY_HASH = bcrypt.hashSync('timing-attack-prevention', 12);

const register = async ({ name, email, password }) => {
  const existing = await prisma.user.findUnique({ where: { email } });
  if (existing) {
    throw ApiError.conflict(
      'An account with this email already exists',
      'EMAIL_IN_USE'
    );
  }

  const user = await prisma.user.create({
    data: { name, email, password: await hashPassword(password) },
    select: publicUserSelect,
  });

  return { user, token: signToken(user.id) };
};

const login = async ({ email, password }) => {
  const user = await prisma.user.findUnique({ where: { email } });
  const passwordHash = user ? user.password : DUMMY_HASH;
  const isValid = await comparePassword(password, passwordHash);

  if (!user || !isValid) {
    throw ApiError.unauthorized('Invalid email or password', 'INVALID_CREDENTIALS');
  }

  return {
    user: {
      id: user.id,
      name: user.name,
      email: user.email,
      role: user.role,
      avatarUrl: user.avatarUrl,
      createdAt: user.createdAt,
    },
    token: signToken(user.id),
  };
};

const getMe = async (userId) => {
  const user = await prisma.user.findUnique({
    where: { id: userId },
    select: publicUserSelect,
  });
  if (!user) {
    throw ApiError.notFound('User not found', 'USER_NOT_FOUND');
  }
  return user;
};

module.exports = { register, login, getMe, publicUserSelect };
