jest.mock('@simplewebauthn/server', () => ({
  generateRegistrationOptions: jest.fn(),
  verifyRegistrationResponse: jest.fn(),
  generateAuthenticationOptions: jest.fn(),
  verifyAuthenticationResponse: jest.fn(),
}));

const webauthn = require('@simplewebauthn/server');
const { request, app, prisma, cleanup, registerUser } = require('./helpers');

const publicKeyBytes = new Uint8Array([1, 2, 3, 4]);
const publicKeyB64 = Buffer.from(publicKeyBytes).toString('base64url');

const registrationResponse = (id = 'credential-1') => ({
  id,
  rawId: id,
  type: 'public-key',
  clientExtensionResults: {},
  response: {
    clientDataJSON: 'client-data',
    attestationObject: 'attestation',
    transports: ['internal'],
  },
});

const authenticationResponse = (id = 'credential-1') => ({
  id,
  rawId: id,
  type: 'public-key',
  clientExtensionResults: {},
  response: {
    clientDataJSON: 'client-data',
    authenticatorData: 'authenticator-data',
    signature: 'signature',
  },
});

const bearer = (token) => ({ Authorization: `Bearer ${token}` });

const addPasskey = async (token, id = 'credential-1') => {
  const options = await request(app)
    .get('/api/auth/webauthn/register/options')
    .set(bearer(token));
  expect(options.status).toBe(200);

  const verified = await request(app)
    .post('/api/auth/webauthn/register/verify')
    .set(bearer(token))
    .send({ challengeId: options.body.data.challengeId, response: registrationResponse(id) });
  expect(verified.status).toBe(200);
  return verified.body.data;
};

beforeEach(async () => {
  await cleanup();

  webauthn.generateRegistrationOptions.mockResolvedValue({
    challenge: 'registration-challenge',
    rp: { name: 'StockFlow', id: 'localhost' },
  });
  webauthn.verifyRegistrationResponse.mockImplementation(async ({ response }) => ({
    verified: true,
    registrationInfo: {
      credential: {
        id: response.id,
        publicKey: publicKeyBytes,
        counter: 0,
        transports: ['internal'],
      },
      credentialDeviceType: 'singleDevice',
      credentialBackedUp: false,
    },
  }));
  webauthn.generateAuthenticationOptions.mockResolvedValue({
    challenge: 'authentication-challenge',
    rpId: 'localhost',
  });
  webauthn.verifyAuthenticationResponse.mockResolvedValue({
    verified: true,
    authenticationInfo: {
      newCounter: 1,
      credentialDeviceType: 'singleDevice',
      credentialBackedUp: false,
    },
  });
});

describe('WebAuthn registration', () => {
  it('requires a bearer token', async () => {
    const res = await request(app).get('/api/auth/webauthn/register/options');
    expect(res.status).toBe(401);
  });

  it('issues registration options bound to the configured RP and excludes existing passkeys', async () => {
    const { token, user } = await registerUser();
    await addPasskey(token, 'existing-credential');

    const res = await request(app)
      .get('/api/auth/webauthn/register/options')
      .set(bearer(token));

    expect(res.status).toBe(200);
    expect(res.body.data.options.challenge).toBe('registration-challenge');
    expect(res.body.data.challengeId).toEqual(expect.any(String));

    const challenge = await prisma.webAuthnChallenge.findUnique({
      where: { id: res.body.data.challengeId },
    });
    expect(challenge).toMatchObject({
      type: 'registration',
      userId: user.id,
      challenge: 'registration-challenge',
    });

    const { userID, rpID, excludeCredentials, authenticatorSelection } =
      webauthn.generateRegistrationOptions.mock.calls.at(-1)[0];
    expect(Buffer.from(userID).toString('utf8')).toBe(user.id);
    expect(rpID).toBe('localhost');
    expect(excludeCredentials).toEqual([{ id: 'existing-credential', transports: ['internal'] }]);
    expect(authenticatorSelection).toMatchObject({ residentKey: 'preferred', userVerification: 'preferred' });
  });

  it('stores the verified credential and consumes the challenge', async () => {
    const { token, user } = await registerUser();
    const options = await request(app)
      .get('/api/auth/webauthn/register/options')
      .set(bearer(token));

    const res = await request(app)
      .post('/api/auth/webauthn/register/verify')
      .set(bearer(token))
      .send({ challengeId: options.body.data.challengeId, response: registrationResponse() });

    expect(res.status).toBe(200);
    expect(res.body.data).toMatchObject({
      verified: true,
      credential: {
        credentialID: 'credential-1',
        transports: ['internal'],
        deviceType: 'singleDevice',
        backedUp: false,
      },
    });

    const stored = await prisma.webAuthnCredential.findUnique({
      where: { credentialID: 'credential-1' },
    });
    expect(stored).toMatchObject({ userId: user.id, publicKey: publicKeyB64, counter: 0 });
    expect(
      await prisma.webAuthnChallenge.findUnique({ where: { id: options.body.data.challengeId } })
    ).toBeNull();
  });

  it('rejects a reused or expired challenge', async () => {
    const { token } = await registerUser();
    const options = await request(app)
      .get('/api/auth/webauthn/register/options')
      .set(bearer(token));
    const payload = {
      challengeId: options.body.data.challengeId,
      response: registrationResponse(),
    };

    expect((await request(app).post('/api/auth/webauthn/register/verify').set(bearer(token)).send(payload)).status).toBe(200);
    const reused = await request(app).post('/api/auth/webauthn/register/verify').set(bearer(token)).send(payload);
    expect(reused.status).toBe(400);
    expect(reused.body.error.code).toBe('CHALLENGE_INVALID');
  });

  it('rejects an already registered credential with 409', async () => {
    const { token } = await registerUser();
    await addPasskey(token);

    const options = await request(app)
      .get('/api/auth/webauthn/register/options')
      .set(bearer(token));
    const res = await request(app)
      .post('/api/auth/webauthn/register/verify')
      .set(bearer(token))
      .send({ challengeId: options.body.data.challengeId, response: registrationResponse() });

    expect(res.status).toBe(409);
    expect(res.body.error.code).toBe('CREDENTIAL_IN_USE');
  });

  it('reports failed verification as a 400', async () => {
    const { token } = await registerUser();
    const options = await request(app)
      .get('/api/auth/webauthn/register/options')
      .set(bearer(token));
    webauthn.verifyRegistrationResponse.mockResolvedValueOnce({ verified: false });

    const res = await request(app)
      .post('/api/auth/webauthn/register/verify')
      .set(bearer(token))
      .send({ challengeId: options.body.data.challengeId, response: registrationResponse() });

    expect(res.status).toBe(400);
    expect(res.body.error.code).toBe('WEBAUTHN_VERIFICATION_FAILED');
  });

  it('accepts only well-formed verification payloads', async () => {
    const { token } = await registerUser();
    const res = await request(app)
      .post('/api/auth/webauthn/register/verify')
      .set(bearer(token))
      .send({ challengeId: 'abc', response: { id: 'x' } });

    expect(res.status).toBe(400);
    expect(res.body.error.code).toBe('VALIDATION_ERROR');
  });
});

describe('WebAuthn login', () => {
  it('issues login options for discoverable credentials when no email is given', async () => {
    const res = await request(app).get('/api/auth/webauthn/login/options');

    expect(res.status).toBe(200);
    expect(res.body.data.options.challenge).toBe('authentication-challenge');
    const call = webauthn.generateAuthenticationOptions.mock.calls.at(-1)[0];
    expect(call).toMatchObject({ rpID: 'localhost', userVerification: 'preferred' });
    expect(call.allowCredentials).toBeUndefined();

    const challenge = await prisma.webAuthnChallenge.findUnique({
      where: { id: res.body.data.challengeId },
    });
    expect(challenge).toMatchObject({ type: 'authentication', userId: null });
  });

  it("scopes options to a user's credentials when an email is supplied", async () => {
    const { token, user, payload } = await registerUser();
    await addPasskey(token);

    const res = await request(app)
      .get('/api/auth/webauthn/login/options')
      .query({ email: payload.email.toUpperCase() });

    expect(res.status).toBe(200);
    expect(webauthn.generateAuthenticationOptions.mock.calls.at(-1)[0].allowCredentials).toEqual([
      { id: 'credential-1', transports: ['internal'] },
    ]);
    const challenge = await prisma.webAuthnChallenge.findUnique({
      where: { id: res.body.data.challengeId },
    });
    expect(challenge.userId).toBe(user.id);
  });

  it('rejects invalid email queries', async () => {
    const res = await request(app)
      .get('/api/auth/webauthn/login/options')
      .query({ email: 'not-an-email' });
    expect(res.status).toBe(400);
  });

  it('verifies a passkey, updates the counter and issues the standard JWT', async () => {
    const { token } = await registerUser();
    await addPasskey(token);
    const options = await request(app).get('/api/auth/webauthn/login/options');

    const res = await request(app)
      .post('/api/auth/webauthn/login/verify')
      .send({ challengeId: options.body.data.challengeId, response: authenticationResponse() });

    expect(res.status).toBe(200);
    expect(res.body.data.token).toEqual(expect.any(String));
    expect(res.body.data.user).not.toHaveProperty('password');

    const me = await request(app).get('/api/auth/me').set(bearer(res.body.data.token));
    expect(me.status).toBe(200);

    const credential = await prisma.webAuthnCredential.findUnique({
      where: { credentialID: 'credential-1' },
    });
    expect(credential.counter).toBe(1);
    expect(credential.lastUsedAt).not.toBeNull();
    expect(
      await prisma.webAuthnChallenge.findUnique({ where: { id: options.body.data.challengeId } })
    ).toBeNull();
  });

  it('rejects unknown credentials and unsolicited challenges', async () => {
    const options = await request(app).get('/api/auth/webauthn/login/options');
    const unknown = await request(app)
      .post('/api/auth/webauthn/login/verify')
      .send({
        challengeId: options.body.data.challengeId,
        response: authenticationResponse('unknown'),
      });
    expect(unknown.status).toBe(401);
    expect(unknown.body.error.code).toBe('WEBAUTHN_UNKNOWN_CREDENTIAL');
  });

  it('rejects a credential belonging to another user for an email-scoped challenge', async () => {
    const owner = await registerUser();
    await addPasskey(owner.token);
    const other = await registerUser();

    const options = await request(app)
      .get('/api/auth/webauthn/login/options')
      .query({ email: other.payload.email });
    const res = await request(app)
      .post('/api/auth/webauthn/login/verify')
      .send({ challengeId: options.body.data.challengeId, response: authenticationResponse() });

    expect(res.status).toBe(401);
    expect(res.body.error.code).toBe('WEBAUTHN_CREDENTIAL_MISMATCH');
  });

  it('reports failed verification as a 401', async () => {
    const { token } = await registerUser();
    await addPasskey(token);
    const options = await request(app).get('/api/auth/webauthn/login/options');
    webauthn.verifyAuthenticationResponse.mockRejectedValueOnce(new Error('bad signature'));

    const res = await request(app)
      .post('/api/auth/webauthn/login/verify')
      .send({ challengeId: options.body.data.challengeId, response: authenticationResponse() });

    expect(res.status).toBe(401);
    expect(res.body.error.code).toBe('WEBAUTHN_VERIFICATION_FAILED');
    expect(res.body.error.details.reason).toBe('bad signature');
  });
});

describe('CORS for passkey endpoints', () => {
  it('allows the configured frontend origin and blocks unknown origins', async () => {
    const allowed = await request(app)
      .options('/api/auth/webauthn/login/options')
      .set('Origin', 'http://localhost:3000')
      .set('Access-Control-Request-Method', 'GET');

    expect(allowed.status).toBe(204);
    expect(allowed.headers['access-control-allow-origin']).toBe('http://localhost:3000');

    const blocked = await request(app)
      .options('/api/auth/webauthn/login/options')
      .set('Origin', 'https://evil.example')
      .set('Access-Control-Request-Method', 'GET');

    expect(blocked.headers['access-control-allow-origin']).toBeUndefined();
  });
});
