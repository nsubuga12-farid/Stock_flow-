const ApiError = require('../utils/ApiError');
const { verifyToken } = require('../utils/jwt');
const prisma = require('../config/database');

// SQLite has no native Prisma enums; allowed roles are enforced here and in the Zod schemas.
const ROLES = Object.freeze({ ADMIN: 'ADMIN', USER: 'USER' });

const protect = async (req, _res, next) => {
  try {
    const header = (req.get('authorization') || '').trim();
    const [scheme, token, ...extra] = header.split(/\s+/);

    if (scheme.toLowerCase() !== 'bearer' || !token || extra.length > 0) {
      throw ApiError.unauthorized('Bearer token required', 'AUTH_REQUIRED');
    }

    const payload = verifyToken(token);
    if (!payload.sub || typeof payload.sub !== 'string') {
      throw ApiError.unauthorized('Invalid token payload', 'AUTH_INVALID');
    }

    const user = await prisma.user.findUnique({
      where: { id: payload.sub },
      select: { id: true, name: true, email: true, role: true, createdAt: true },
    });
    if (!user) {
      throw ApiError.unauthorized('Account no longer exists', 'AUTH_INVALID');
    }

    req.user = user;
    next();
  } catch (error) {
    if (error instanceof ApiError) return next(error);
    if (error.name === 'TokenExpiredError') {
      return next(ApiError.unauthorized('Token has expired', 'AUTH_EXPIRED'));
    }
    if (error.name === 'JsonWebTokenError' || error.name === 'NotBeforeError') {
      return next(ApiError.unauthorized('Invalid token', 'AUTH_INVALID'));
    }
    next(error);
  }
};

// Must be used after `protect`: requires an authenticated user with the ADMIN role.
const requireAdmin = (req, _res, next) => {
  if (req.user?.role !== ROLES.ADMIN) {
    return next(
      ApiError.forbidden('Administrator access required', 'FORBIDDEN')
    );
  }
  next();
};

module.exports = { protect, requireAdmin, ROLES };
