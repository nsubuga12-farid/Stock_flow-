const request = require('supertest');
const app = require('../src/app');
const prisma = require('../src/config/database');

const cleanup = async () => {
  await prisma.stockMovement.deleteMany();
  await prisma.product.deleteMany();
  await prisma.webAuthnChallenge.deleteMany();
  await prisma.user.deleteMany();
};

const registerUser = async (overrides = {}) => {
  const payload = {
    name: 'Test User',
    email: `user-${Date.now()}-${Math.random().toString(36).slice(2)}@example.com`,
    password: 'Password123!',
    ...overrides,
  };

  const response = await request(app).post('/api/auth/register').send(payload);
  if (response.status !== 201) {
    throw new Error(`Registration failed: ${JSON.stringify(response.body)}`);
  }

  return { ...response.body.data, payload };
};

const registerAdmin = async (overrides = {}) => {
  const user = await registerUser(overrides);
  await prisma.user.update({
    where: { id: user.user.id },
    data: { role: 'ADMIN' },
  });
  return user;
};

const createProduct = async (token, overrides = {}) => {
  const res = await request(app)
    .post('/api/products')
    .set('Authorization', `Bearer ${token}`)
    .send({ name: 'Wireless Mouse', sku: 'SKU-DEFAULT', ...overrides });

  if (res.status !== 201) {
    throw new Error(`Product creation failed: ${JSON.stringify(res.body)}`);
  }
  return res.body.data.product;
};

module.exports = {
  request,
  app,
  prisma,
  cleanup,
  registerUser,
  registerAdmin,
  createProduct,
};
