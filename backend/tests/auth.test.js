const { request, app, prisma, cleanup, registerUser } = require('./helpers');

afterAll(async () => {
  await prisma.$disconnect();
});

describe('Authentication', () => {
  beforeEach(cleanup);

  describe('POST /api/auth/register', () => {
    it('creates a user, hashes the password and returns a token', async () => {
      const payload = {
        name: 'Alice Example',
        email: 'alice@example.com',
        password: 'Password123!',
      };

      const res = await request(app).post('/api/auth/register').send(payload);

      expect(res.status).toBe(201);
      expect(res.body.success).toBe(true);
      expect(res.body.data.user).toMatchObject({
        name: payload.name,
        email: payload.email,
      });
      expect(res.body.data.user.id).toEqual(expect.any(String));
      expect(res.body.data.user.password).toBeUndefined();
      expect(res.body.data.token).toEqual(expect.any(String));

      const stored = await prisma.user.findUnique({ where: { email: payload.email } });
      expect(stored.password).not.toBe(payload.password);
      expect(stored.password).toMatch(/^\$2[aby]\$/);
    });

    it('normalizes the email to lowercase and trims whitespace', async () => {
      const res = await request(app).post('/api/auth/register').send({
        name: 'Bob Example',
        email: '  BOB@Example.COM ',
        password: 'Password123!',
      });

      expect(res.status).toBe(201);
      expect(res.body.data.user.email).toBe('bob@example.com');
    });

    it('rejects invalid input with 400 and field details', async () => {
      const res = await request(app).post('/api/auth/register').send({
        name: 'X',
        email: 'not-an-email',
        password: 'short',
      });

      expect(res.status).toBe(400);
      expect(res.body.error.code).toBe('VALIDATION_ERROR');
      expect(res.body.error.details.issues).toEqual(
        expect.arrayContaining([
          expect.objectContaining({ field: 'body.email' }),
        ])
      );
    });

    it('rejects a duplicate email with 409', async () => {
      const payload = {
        name: 'Carol Example',
        email: 'carol@example.com',
        password: 'Password123!',
      };
      await request(app).post('/api/auth/register').send(payload);

      const res = await request(app).post('/api/auth/register').send(payload);

      expect(res.status).toBe(409);
      expect(res.body.error.code).toBe('EMAIL_IN_USE');
    });
  });

  describe('POST /api/auth/login', () => {
    it('logs in with valid credentials', async () => {
      const user = await registerUser();

      const res = await request(app)
        .post('/api/auth/login')
        .send({ email: user.payload.email, password: user.payload.password });

      expect(res.status).toBe(200);
      expect(res.body.data.user.email).toBe(user.payload.email);
      expect(res.body.data.token).toEqual(expect.any(String));
    });

    it('rejects a wrong password with 401', async () => {
      const user = await registerUser();

      const res = await request(app)
        .post('/api/auth/login')
        .send({ email: user.payload.email, password: 'WrongPassword1!' });

      expect(res.status).toBe(401);
      expect(res.body.error.code).toBe('INVALID_CREDENTIALS');
    });

    it('rejects an unknown email with the same 401 response', async () => {
      const res = await request(app)
        .post('/api/auth/login')
        .send({ email: 'nobody@example.com', password: 'Password123!' });

      expect(res.status).toBe(401);
      expect(res.body.error.code).toBe('INVALID_CREDENTIALS');
    });
  });

  describe('GET /api/auth/me', () => {
    it('returns the authenticated user', async () => {
      const user = await registerUser();

      const res = await request(app)
        .get('/api/auth/me')
        .set('Authorization', `Bearer ${user.token}`);

      expect(res.status).toBe(200);
      expect(res.body.data.user.email).toBe(user.payload.email);
    });

    it('rejects missing or malformed tokens', async () => {
      const missing = await request(app).get('/api/auth/me');
      const malformed = await request(app)
        .get('/api/auth/me')
        .set('Authorization', 'Bearer not-a-jwt');

      expect(missing.status).toBe(401);
      expect(malformed.status).toBe(401);
      expect(malformed.body.error.code).toBe('AUTH_INVALID');
    });
  });

  describe('Unknown routes', () => {
    it('returns a JSON 404', async () => {
      const res = await request(app).get('/api/does-not-exist');

      expect(res.status).toBe(404);
      expect(res.body.error.code).toBe('ROUTE_NOT_FOUND');
    });
  });
});
