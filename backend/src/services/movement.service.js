const prisma = require('../config/database');
const ApiError = require('../utils/ApiError');

const movementInclude = {
  product: { select: { id: true, name: true, sku: true, qty: true } },
};

const list = async (options) => {
  const { productId, action, sort, page, limit } = options;
  const where = {};

  if (productId) where.productId = productId;
  if (action) where.action = action;

  const [movements, total] = await prisma.$transaction([
    prisma.stockMovement.findMany({
      where,
      include: movementInclude,
      orderBy: { createdAt: sort === 'createdAt_asc' ? 'asc' : 'desc' },
      skip: (page - 1) * limit,
      take: limit,
    }),
    prisma.stockMovement.count({ where }),
  ]);

  return {
    movements,
    meta: {
      page,
      limit,
      total,
      totalPages: Math.ceil(total / limit),
      hasNext: page * limit < total,
    },
  };
};

const getById = async (id) => {
  const movement = await prisma.stockMovement.findUnique({
    where: { id },
    include: movementInclude,
  });
  if (!movement) {
    throw ApiError.notFound('Stock movement not found', 'MOVEMENT_NOT_FOUND');
  }
  return movement;
};

const create = async (data) => {
  const { productId, action, quantity, note } = data;

  return prisma.$transaction(async (tx) => {
    const product = await tx.product.findUnique({ where: { id: productId } });
    if (!product) {
      throw ApiError.notFound('Product not found', 'PRODUCT_NOT_FOUND');
    }
    if (action === 'out' && quantity > product.qty) {
      throw ApiError.badRequest(
        'Insufficient stock to record this movement',
        'INSUFFICIENT_STOCK',
        { available: product.qty, requested: quantity }
      );
    }

    await tx.product.update({
      where: { id: productId },
      data: { qty: { increment: action === 'in' ? quantity : -quantity } },
    });

    return tx.stockMovement.create({
      data: { productId, action, quantity, note },
      include: movementInclude,
    });
  });
};

module.exports = { list, getById, create };
