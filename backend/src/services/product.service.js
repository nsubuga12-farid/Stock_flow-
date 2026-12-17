const prisma = require('../config/database');
const ApiError = require('../utils/ApiError');

const orderByMap = {
  name_asc: { name: 'asc' },
  name_desc: { name: 'desc' },
  sku_asc: { sku: 'asc' },
  sku_desc: { sku: 'desc' },
  qty_asc: { qty: 'asc' },
  qty_desc: { qty: 'desc' },
};

const list = async (options) => {
  const { search, sort, page, limit } = options;
  const where = {};

  if (search) {
    where.OR = [
      { name: { contains: search } },
      { sku: { contains: search } },
      { barcode: { contains: search } },
    ];
  }

  const [products, total] = await prisma.$transaction([
    prisma.product.findMany({
      where,
      orderBy: orderByMap[sort] || orderByMap.name_asc,
      skip: (page - 1) * limit,
      take: limit,
    }),
    prisma.product.count({ where }),
  ]);

  return {
    products,
    meta: {
      page,
      limit,
      total,
      totalPages: Math.ceil(total / limit),
      hasNext: page * limit < total,
    },
  };
};

const findById = async (id) => {
  const product = await prisma.product.findUnique({ where: { id } });
  if (!product) {
    throw ApiError.notFound('Product not found', 'PRODUCT_NOT_FOUND');
  }
  return product;
};

const create = (data) => prisma.product.create({ data });

const getById = (id) => findById(id);

const getByBarcode = async (barcode) => {
  const product = await prisma.product.findFirst({ where: { barcode } });
  if (!product) {
    throw ApiError.notFound(
      'No product found for that barcode',
      'PRODUCT_NOT_FOUND'
    );
  }
  return product;
};

const update = async (id, data) => {
  await findById(id);
  return prisma.product.update({ where: { id }, data });
};

const remove = async (id) => {
  await findById(id);
  await prisma.product.delete({ where: { id } });
};

module.exports = { list, create, getById, getByBarcode, update, remove };
