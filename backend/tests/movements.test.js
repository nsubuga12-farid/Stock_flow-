const {
  request,
  app,
  prisma,
  cleanup,
  registerUser,
  registerAdmin,
  createProduct,
} = require('./helpers');

const auth = (token) => ({ Authorization: `Bearer ${token}` });

describe('Stock movements', () => {
  let user;
  let admin;
  let product;

  beforeEach(async () => {
    await cleanup();
    user = await registerUser();
    admin = await registerAdmin();
    product = await createProduct(admin.token, {
      name: 'USB-C Hub',
      sku: 'HUB-1',
      qty: 10,
    });
  });

  afterAll(async () => {
    await prisma.$disconnect();
  });

  it('requires authentication', async () => {
    const res = await request(app).get('/api/movements');

    expect(res.status).toBe(401);
    expect(res.body.error.code).toBe('AUTH_REQUIRED');
  });

  describe('POST /api/movements', () => {
    it('records an inbound movement and increases stock', async () => {
      const res = await request(app)
        .post('/api/movements')
        .set(auth(user.token))
        .send({
          productId: product.id,
          action: 'in',
          quantity: 5,
          note: 'Restock',
        });

      expect(res.status).toBe(201);
      expect(res.body.data.movement).toMatchObject({
        productId: product.id,
        action: 'in',
        quantity: 5,
        note: 'Restock',
        product: { id: product.id, qty: 15 },
      });

      const updated = await request(app)
        .get(`/api/products/${product.id}`)
        .set(auth(user.token));
      expect(updated.body.data.product.qty).toBe(15);
    });

    it('records an outbound movement and decreases stock', async () => {
      const res = await request(app)
        .post('/api/movements')
        .set(auth(user.token))
        .send({ productId: product.id, action: 'out', quantity: 4 });

      expect(res.status).toBe(201);
      expect(res.body.data.movement.product.qty).toBe(6);
    });

    it('rejects insufficient stock, unknown products and invalid input', async () => {
      const insufficient = await request(app)
        .post('/api/movements')
        .set(auth(user.token))
        .send({ productId: product.id, action: 'out', quantity: 99 });
      const unknown = await request(app)
        .post('/api/movements')
        .set(auth(user.token))
        .send({ productId: 'not-a-cuid', action: 'in', quantity: 1 });
      const invalid = await request(app)
        .post('/api/movements')
        .set(auth(user.token))
        .send({ productId: product.id, action: 'sideways', quantity: 0 });

      expect(insufficient.status).toBe(400);
      expect(insufficient.body.error.code).toBe('INSUFFICIENT_STOCK');
      expect(unknown.status).toBe(400);
      expect(invalid.status).toBe(400);
      expect(invalid.body.error.code).toBe('VALIDATION_ERROR');
    });
  });

  describe('GET /api/movements', () => {
    it('lists movements with filters and pagination metadata', async () => {
      await request(app)
        .post('/api/movements')
        .set(auth(user.token))
        .send({ productId: product.id, action: 'in', quantity: 2 });
      await request(app)
        .post('/api/movements')
        .set(auth(user.token))
        .send({ productId: product.id, action: 'out', quantity: 3 });

      const res = await request(app)
        .get(`/api/movements?productId=${product.id}&action=out&page=1&limit=1`)
        .set(auth(user.token));

      expect(res.status).toBe(200);
      expect(res.body.movements).toHaveLength(1);
      expect(res.body.movements[0]).toMatchObject({
        action: 'out',
        quantity: 3,
      });
      expect(res.body.meta).toMatchObject({ page: 1, limit: 1, total: 1 });
    });

    it('returns a movement by id', async () => {
      const created = await request(app)
        .post('/api/movements')
        .set(auth(user.token))
        .send({ productId: product.id, action: 'in', quantity: 1 });

      const res = await request(app)
        .get(`/api/movements/${created.body.data.movement.id}`)
        .set(auth(user.token));

      expect(res.status).toBe(200);
      expect(res.body.data.movement.quantity).toBe(1);
    });
  });

  it('removes movements when their product is deleted', async () => {
    await request(app)
      .post('/api/movements')
      .set(auth(user.token))
      .send({ productId: product.id, action: 'in', quantity: 1 });

    await prisma.product.delete({ where: { id: product.id } });

    expect(await prisma.stockMovement.count()).toBe(0);
  });
});
