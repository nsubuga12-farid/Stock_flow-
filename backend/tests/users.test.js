const { request, app, prisma, cleanup, registerUser, registerAdmin } = require('./helpers');

afterAll(async () => {
  await prisma.$disconnect();
});

describe('User & role management', () => {
  beforeEach(cleanup);

  describe('GET /api/users', () => {
    it('lets an admin list registered users without password hashes', async () => {
      const admin = await registerAdmin();
      await registerUser({ name: 'Team Member' });

      const res = await request(app)
        .get('/api/users')
        .set('Authorization', `Bearer ${admin.token}`);

      expect(res.status).toBe(200);
      expect(res.body.data.users).toHaveLength(2);
      expect(res.body.data.users[0]).not.toHaveProperty('password');
      expect(res.body.data.users.map((u) => u.role)).toEqual(
        expect.arrayContaining(['ADMIN', 'USER'])
      );
    });

    it('rejects a normal user with 403', async () => {
      const user = await registerUser();

      const res = await request(app)
        .get('/api/users')
        .set('Authorization', `Bearer ${user.token}`);

      expect(res.status).toBe(403);
      expect(res.body.error.code).toBe('FORBIDDEN');
    });
  });

  describe('PUT /api/users/:id/role', () => {
    it('lets an admin promote a user and demote an admin', async () => {
      const admin = await registerAdmin();
      const member = await registerUser();
      const headers = { Authorization: `Bearer ${admin.token}` };

      const promoted = await request(app)
        .put(`/api/users/${member.user.id}/role`)
        .set(headers)
        .send({ role: 'ADMIN' });

      expect(promoted.status).toBe(200);
      expect(promoted.body.data.user).toMatchObject({
        id: member.user.id,
        role: 'ADMIN',
      });
      expect(promoted.body.data.user).not.toHaveProperty('password');

      const demoted = await request(app)
        .put(`/api/users/${member.user.id}/role`)
        .set(headers)
        .send({ role: 'USER' });

      expect(demoted.status).toBe(200);
      expect(demoted.body.data.user.role).toBe('USER');
      expect(
        (await prisma.user.findUnique({ where: { id: member.user.id } })).role
      ).toBe('USER');
    });

    it('returns 404 for an unknown user id', async () => {
      const admin = await registerAdmin();

      const res = await request(app)
        .put('/api/users/does-not-exist/role')
        .set('Authorization', `Bearer ${admin.token}`)
        .send({ role: 'ADMIN' });

      expect(res.status).toBe(404);
      expect(res.body.error.code).toBe('USER_NOT_FOUND');
    });

    it('rejects an unsupported role with 400', async () => {
      const admin = await registerAdmin();
      const member = await registerUser();

      const res = await request(app)
        .put(`/api/users/${member.user.id}/role`)
        .set('Authorization', `Bearer ${admin.token}`)
        .send({ role: 'OWNER' });

      expect(res.status).toBe(400);
      expect(res.body.error.code).toBe('VALIDATION_ERROR');
    });

    it('does not allow an admin to change their own role', async () => {
      const admin = await registerAdmin();

      const res = await request(app)
        .put(`/api/users/${admin.user.id}/role`)
        .set('Authorization', `Bearer ${admin.token}`)
        .send({ role: 'USER' });

      expect(res.status).toBe(400);
      expect(res.body.error.code).toBe('SELF_ROLE_CHANGE');
      expect(
        (await prisma.user.findUnique({ where: { id: admin.user.id } })).role
      ).toBe('ADMIN');
    });

    it('rejects unauthenticated and non-admin callers', async () => {
      const member = await registerUser();
      const admin = await registerAdmin();

      const anonymous = await request(app)
        .put(`/api/users/${member.user.id}/role`)
        .send({ role: 'ADMIN' });
      expect(anonymous.status).toBe(401);

      const forbidden = await request(app)
        .put(`/api/users/${admin.user.id}/role`)
        .set('Authorization', `Bearer ${member.token}`)
        .send({ role: 'ADMIN' });
      expect(forbidden.status).toBe(403);
    });
  });
});
