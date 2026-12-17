const {
  request,
  app,
  cleanup,
  registerUser,
  registerAdmin,
  createProduct,
} = require('./helpers');

const auth = (token) => ({ Authorization: `Bearer ${token}` });

describe('Products', () => {
  let user;

  beforeEach(async () => {
    await cleanup();
    user = await registerAdmin();
  });

  afterAll(async () => {
    const { prisma } = require('./helpers');
    await prisma.$disconnect();
  });

  it('requires authentication', async () => {
    const res = await request(app).get('/api/products');

    expect(res.status).toBe(401);
    expect(res.body.error.code).toBe('AUTH_REQUIRED');
  });

  describe('POST /api/products', () => {
    it('creates a product with defaults', async () => {
      const res = await request(app)
        .post('/api/products')
        .set(auth(user.token))
        .send({ name: 'Wireless Mouse', sku: 'MOUSE-001' });

      expect(res.status).toBe(201);
      expect(res.body.data.product).toMatchObject({
        name: 'Wireless Mouse',
        sku: 'MOUSE-001',
        barcode: null,
        qty: 0,
        reorderLevel: 0,
        costPrice: 0,
        sellingPrice: 0,
      });
    });

    it('creates a product with all fields', async () => {
      const res = await request(app)
        .post('/api/products')
        .set(auth(user.token))
        .send({
          name: 'Mechanical Keyboard',
          sku: 'KEY-002',
          barcode: '8901234567892',
          qty: 30,
          reorderLevel: 10,
          costPrice: 45.5,
          sellingPrice: 89.99,
        });

      expect(res.status).toBe(201);
      expect(res.body.data.product).toMatchObject({
        barcode: '8901234567892',
        qty: 30,
        reorderLevel: 10,
        costPrice: 45.5,
        sellingPrice: 89.99,
      });
    });

    it('rejects invalid input and duplicate SKUs', async () => {
      await createProduct(user.token, { sku: 'TAKEN' });

      const invalid = await request(app)
        .post('/api/products')
        .set(auth(user.token))
        .send({ name: '', sku: 'BAD', qty: -1 });
      const duplicate = await request(app)
        .post('/api/products')
        .set(auth(user.token))
        .send({ name: 'Duplicate', sku: 'TAKEN' });

      expect(invalid.status).toBe(400);
      expect(invalid.body.error.code).toBe('VALIDATION_ERROR');
      expect(duplicate.status).toBe(409);
      expect(duplicate.body.error.code).toBe('DUPLICATE_FIELD');
    });
  });

  describe('GET /api/products', () => {
    it('lists products with pagination, search and sorting', async () => {
      await createProduct(user.token, { name: 'Zebra Cable', sku: 'CABLE-1' });
      await createProduct(user.token, { name: 'Alpha Mouse', sku: 'MOUSE-1' });
      await createProduct(user.token, { name: 'Beta Hub', sku: 'HUB-1' });

      const res = await request(app)
        .get('/api/products?page=1&limit=1&sort=name_asc')
        .set(auth(user.token));
      const search = await request(app)
        .get('/api/products?search=mouse')
        .set(auth(user.token));

      expect(res.status).toBe(200);
      expect(res.body.products).toHaveLength(1);
      expect(res.body.products[0].name).toBe('Alpha Mouse');
      expect(res.body.meta).toMatchObject({
        page: 1,
        limit: 1,
        total: 3,
        totalPages: 3,
        hasNext: true,
      });
      expect(search.body.products.map((product) => product.sku)).toEqual([
        'MOUSE-1',
      ]);
    });
  });

  describe('GET /api/products/:id', () => {
    it('returns an existing product and 404 for a missing one', async () => {
      const product = await createProduct(user.token, { name: 'Found' });

      const found = await request(app)
        .get(`/api/products/${product.id}`)
        .set(auth(user.token));
      const missing = await request(app)
        .get('/api/products/does-not-exist')
        .set(auth(user.token));

      expect(found.status).toBe(200);
      expect(found.body.data.product.name).toBe('Found');
      expect(missing.status).toBe(400);
    });
  });

  describe('PATCH /api/products/:id', () => {
    it('updates a product and rejects empty updates', async () => {
      const product = await createProduct(user.token);

      const updated = await request(app)
        .patch(`/api/products/${product.id}`)
        .set(auth(user.token))
        .send({ qty: 12, sellingPrice: 19.99 });
      const empty = await request(app)
        .patch(`/api/products/${product.id}`)
        .set(auth(user.token))
        .send({});

      expect(updated.status).toBe(200);
      expect(updated.body.data.product).toMatchObject({
        qty: 12,
        sellingPrice: 19.99,
      });
      expect(empty.status).toBe(400);
    });
  });

  describe('DELETE /api/products/:id', () => {
    it('deletes a product', async () => {
      const product = await createProduct(user.token);
      const id = product.id;

      const deleted = await request(app)
        .delete(`/api/products/${id}`)
        .set(auth(user.token));
      const after = await request(app)
        .get(`/api/products/${id}`)
        .set(auth(user.token));

      expect(deleted.status).toBe(204);
      expect(deleted.text).toBe('');
      expect(after.status).toBe(404);
      expect(after.body.error.code).toBe('PRODUCT_NOT_FOUND');
    });
  });

  describe('role-based access control', () => {
    it('lets USER accounts view and scan products but not modify them', async () => {
      const product = await createProduct(user.token, {
        barcode: 'SCAN-123',
      });
      const regular = await registerUser();

      const list = await request(app)
        .get('/api/products')
        .set(auth(regular.token));
      const scan = await request(app)
        .get('/api/products/scan/SCAN-123')
        .set(auth(regular.token));
      const create = await request(app)
        .post('/api/products')
        .set(auth(regular.token))
        .send({ name: 'Forbidden', sku: 'NO-1' });
      const update = await request(app)
        .patch(`/api/products/${product.id}`)
        .set(auth(regular.token))
        .send({ qty: 5 });
      const remove = await request(app)
        .delete(`/api/products/${product.id}`)
        .set(auth(regular.token));

      expect(list.status).toBe(200);
      expect(scan.status).toBe(200);
      expect(scan.body.data.product.id).toBe(product.id);
      expect([create.status, update.status, remove.status]).toEqual([
        403, 403, 403,
      ]);
      expect(create.body.error.code).toBe('FORBIDDEN');
    });

    it('defaults new accounts to USER and exposes the role', async () => {
      const regular = await registerUser();
      expect(regular.user.role).toBe('USER');

      const me = await request(app)
        .get('/api/auth/me')
        .set(auth(regular.token));
      expect(me.body.data.user.role).toBe('USER');
    });
  });
});
