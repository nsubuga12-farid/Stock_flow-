const fs = require('fs');
const path = require('path');
const config = require('../src/config');
const { request, app, cleanup, registerUser } = require('./helpers');

const auth = (token) => ({ Authorization: `Bearer ${token}` });
const png = Buffer.from('89504e470d0a1a0a', 'hex');
const filePathFor = (avatarUrl) =>
  path.join(config.uploadDir, path.basename(avatarUrl));

describe('Profile picture upload', () => {
  let token;

  beforeEach(async () => {
    await cleanup();
    const user = await registerUser();
    token = user.token;
  });

  afterAll(async () => {
    const { prisma } = require('./helpers');
    await prisma.$disconnect();
  });

  it('requires authentication', async () => {
    const res = await request(app)
      .post('/api/users/me/avatar')
      .attach('avatar', png, { filename: 'me.png', contentType: 'image/png' });
    expect(res.status).toBe(401);
  });

  it('uploads an avatar, serves it, and exposes it in /auth/me', async () => {
    const res = await request(app)
      .post('/api/users/me/avatar')
      .set(auth(token))
      .attach('avatar', png, { filename: 'me.png', contentType: 'image/png' });

    expect(res.status).toBe(200);
    const { avatarUrl } = res.body.data.user;
    expect(avatarUrl).toMatch(/^\/uploads\/[^/]+\.png$/);
    expect(fs.existsSync(filePathFor(avatarUrl))).toBe(true);

    const fetched = await request(app).get(avatarUrl);
    expect(fetched.status).toBe(200);
    expect(fetched.headers['content-type']).toMatch(/image\/png/);

    const me = await request(app).get('/api/auth/me').set(auth(token));
    expect(me.body.data.user.avatarUrl).toBe(avatarUrl);
  });

  it('rejects a non-image file', async () => {
    const res = await request(app)
      .post('/api/users/me/avatar')
      .set(auth(token))
      .attach('avatar', Buffer.from('hello'), {
        filename: 'notes.txt',
        contentType: 'text/plain',
      });

    expect(res.status).toBe(400);
    expect(res.body.error.code).toBe('INVALID_FILE_TYPE');
  });

  it('rejects files over the size limit', async () => {
    const res = await request(app)
      .post('/api/users/me/avatar')
      .set(auth(token))
      .attach('avatar', Buffer.alloc(config.maxAvatarBytes + 1), {
        filename: 'huge.png',
        contentType: 'image/png',
      });

    expect(res.status).toBe(400);
    expect(res.body.error.code).toBe('FILE_TOO_LARGE');
  });

  it('requires the avatar form field', async () => {
    const res = await request(app).post('/api/users/me/avatar').set(auth(token));
    expect(res.status).toBe(400);
    expect(res.body.error.code).toBe('NO_FILE');
  });

  it('replaces the old avatar and deletes the previous file', async () => {
    const first = await request(app)
      .post('/api/users/me/avatar')
      .set(auth(token))
      .attach('avatar', png, { filename: 'first.png', contentType: 'image/png' });
    const oldPath = filePathFor(first.body.data.user.avatarUrl);

    const second = await request(app)
      .post('/api/users/me/avatar')
      .set(auth(token))
      .attach('avatar', png, { filename: 'second.png', contentType: 'image/png' });

    expect(second.status).toBe(200);
    expect(fs.existsSync(oldPath)).toBe(false);
    expect(fs.existsSync(filePathFor(second.body.data.user.avatarUrl))).toBe(true);
  });

  it('deletes the avatar record and file', async () => {
    const uploaded = await request(app)
      .post('/api/users/me/avatar')
      .set(auth(token))
      .attach('avatar', png, { filename: 'me.png', contentType: 'image/png' });
    const storedPath = filePathFor(uploaded.body.data.user.avatarUrl);

    const res = await request(app)
      .delete('/api/users/me/avatar')
      .set(auth(token));

    expect(res.status).toBe(200);
    expect(res.body.data.user.avatarUrl).toBeNull();
    expect(fs.existsSync(storedPath)).toBe(false);
  });
});
