const fs = require('fs');
const path = require('path');
const config = require('../src/config');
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
const png = Buffer.from('89504e470d0a1a0a', 'hex');
const filePathFor = (imageUrl) =>
  path.join(config.uploadDir, path.basename(imageUrl));

describe('Product images', () => {
  let admin;

  beforeEach(async () => {
    await cleanup();
    admin = await registerAdmin();
  });

  afterAll(async () => {
    await prisma.$disconnect();
  });

  it('requires authentication to upload', async () => {
    const res = await request(app)
      .post('/api/products/images')
      .attach('image', png, { filename: 'mouse.png', contentType: 'image/png' });

    expect(res.status).toBe(401);
  });

  it('forbids USER accounts from uploading product images', async () => {
    const product = await createProduct(admin.token);
    const regular = await registerUser();

    const standalone = await request(app)
      .post('/api/products/images')
      .set(auth(regular.token))
      .attach('image', png, { filename: 'mouse.png', contentType: 'image/png' });
    const attached = await request(app)
      .post(`/api/products/${product.id}/image`)
      .set(auth(regular.token))
      .attach('image', png, { filename: 'mouse.png', contentType: 'image/png' });

    expect(standalone.status).toBe(403);
    expect(attached.status).toBe(403);
  });

  it('uploads an image, attaches it to a product and serves the file', async () => {
    const product = await createProduct(admin.token);

    const res = await request(app)
      .post(`/api/products/${product.id}/image`)
      .set(auth(admin.token))
      .attach('image', png, { filename: 'mouse.png', contentType: 'image/png' });

    expect(res.status).toBe(200);
    const { imageUrl } = res.body.data.product;
    expect(imageUrl).toMatch(/^\/uploads\/[^/]+\.png$/);
    expect(fs.existsSync(filePathFor(imageUrl))).toBe(true);

    const fetched = await request(app).get(imageUrl);
    expect(fetched.status).toBe(200);
    expect(fetched.headers['content-type']).toMatch(/image\/png/);
    expect(res.body.data.product.imageUrl).toBe(imageUrl);
  });

  it('returns an upload URL for use in create/update payloads', async () => {
    const res = await request(app)
      .post('/api/products/images')
      .set(auth(admin.token))
      .attach('image', png, { filename: 'hub.png', contentType: 'image/png' });

    expect(res.status).toBe(201);
    expect(res.body.data.imageUrl).toMatch(/^\/uploads\/[^/]+\.png$/);

    const created = await request(app)
      .post('/api/products')
      .set(auth(admin.token))
      .send({
        name: 'Hub',
        sku: 'IMG-HUB',
        imageUrl: res.body.data.imageUrl,
      });
    expect(created.status).toBe(201);
    expect(created.body.data.product.imageUrl).toBe(res.body.data.imageUrl);
  });

  it('replaces the previous image and deletes the old file', async () => {
    const product = await createProduct(admin.token);
    const first = await request(app)
      .post(`/api/products/${product.id}/image`)
      .set(auth(admin.token))
      .attach('image', png, { filename: 'first.png', contentType: 'image/png' });
    const oldPath = filePathFor(first.body.data.product.imageUrl);

    const second = await request(app)
      .post(`/api/products/${product.id}/image`)
      .set(auth(admin.token))
      .attach('image', png, { filename: 'second.png', contentType: 'image/png' });

    expect(second.status).toBe(200);
    expect(fs.existsSync(oldPath)).toBe(false);
    expect(fs.existsSync(filePathFor(second.body.data.product.imageUrl))).toBe(
      true
    );
  });

  it('rejects non-image uploads and missing files', async () => {
    const product = await createProduct(admin.token);
    const invalid = await request(app)
      .post(`/api/products/${product.id}/image`)
      .set(auth(admin.token))
      .attach('image', Buffer.from('hello'), {
        filename: 'notes.txt',
        contentType: 'text/plain',
      });
    const missing = await request(app)
      .post(`/api/products/${product.id}/image`)
      .set(auth(admin.token));

    expect(invalid.status).toBe(400);
    expect(invalid.body.error.code).toBe('INVALID_FILE_TYPE');
    expect(missing.status).toBe(400);
    expect(missing.body.error.code).toBe('NO_FILE');
  });
});
