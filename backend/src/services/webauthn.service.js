const {
  generateRegistrationOptions,
  verifyRegistrationResponse,
  generateAuthenticationOptions,
  verifyAuthenticationResponse,
} = require('@simplewebauthn/server');
const prisma = require('../config/database');
const config = require('../config');
const ApiError = require('../utils/ApiError');
const { signToken } = require('../utils/jwt');
const { publicUserSelect } = require('./auth.service');
const {
  toBase64URL,
  fromBase64URL,
  parseTransports,
  serializeTransports,
} = require('../utils/webauthn');

const CHALLENGE_TYPE = Object.freeze({
  REGISTRATION: 'registration',
  AUTHENTICATION: 'authentication',
});

const userVerification = config.webauthn.requireUserVerification
  ? 'required'
  : 'preferred';

const credentialDescriptor = (credential) => {
  const transports = parseTransports(credential.transports);
  return transports.length > 0
    ? { id: credential.credentialID, transports }
    : { id: credential.credentialID };
};

const createChallenge = async ({ challenge, type, userId }) => {
  // Opportunistic cleanup of challenges that were never completed.
  await prisma.webAuthnChallenge.deleteMany({
    where: { expiresAt: { lt: new Date() } },
  });

  const record = await prisma.webAuthnChallenge.create({
    data: {
      challenge,
      type,
      userId,
      expiresAt: new Date(Date.now() + config.webauthn.challengeTtlMs),
    },
    select: { id: true },
  });
  return record.id;
};

// Challenges are single-use. Claiming via deleteMany makes concurrent submissions
// of the same challenge safe: only one request can claim it.
const consumeChallenge = async ({ id, type, userId }) => {
  const now = new Date();
  const record = await prisma.webAuthnChallenge.findUnique({ where: { id } });

  if (
    !record ||
    record.type !== type ||
    record.expiresAt <= now ||
    (userId && record.userId !== userId)
  ) {
    throw ApiError.badRequest(
      'Passkey challenge is invalid or has expired',
      'CHALLENGE_INVALID'
    );
  }

  const claimed = await prisma.webAuthnChallenge.deleteMany({
    where: {
      id,
      challenge: record.challenge,
      type,
      expiresAt: { gt: now },
    },
  });
  if (claimed.count !== 1) {
    throw ApiError.badRequest(
      'Passkey challenge has already been used',
      'CHALLENGE_INVALID'
    );
  }

  return record;
};

const registrationOptions = async (userId) => {
  const user = await prisma.user.findUnique({
    where: { id: userId },
    select: {
      id: true,
      name: true,
      email: true,
      credentials: {
        select: { credentialID: true, transports: true },
      },
    },
  });
  if (!user) {
    throw ApiError.notFound('User not found', 'USER_NOT_FOUND');
  }

  const options = await generateRegistrationOptions({
    rpName: config.webauthn.rpName,
    rpID: config.webauthn.rpID,
    // v13 expects raw bytes for the user handle; the cuid is stable and unique.
    userID: Buffer.from(user.id, 'utf8'),
    userName: user.email,
    userDisplayName: user.name,
    attestationType: 'none',
    authenticatorSelection: {
      residentKey: 'preferred',
      userVerification,
    },
    excludeCredentials: user.credentials.map(credentialDescriptor),
  });

  const challengeId = await createChallenge({
    challenge: options.challenge,
    type: CHALLENGE_TYPE.REGISTRATION,
    userId,
  });

  return { challengeId, options };
};

const registerCredential = async (userId, { challengeId, response }) => {
  const challenge = await consumeChallenge({
    id: challengeId,
    type: CHALLENGE_TYPE.REGISTRATION,
    userId,
  });

  let verification;
  try {
    verification = await verifyRegistrationResponse({
      response,
      expectedChallenge: challenge.challenge,
      expectedOrigin: config.webauthn.origins,
      expectedRPID: config.webauthn.rpID,
      requireUserVerification: config.webauthn.requireUserVerification,
    });
  } catch (error) {
    throw ApiError.badRequest(
      'Passkey registration could not be verified',
      'WEBAUTHN_VERIFICATION_FAILED',
      { reason: error.message }
    );
  }

  const info = verification.registrationInfo;
  if (!verification.verified || !info) {
    throw ApiError.badRequest(
      'Passkey registration could not be verified',
      'WEBAUTHN_VERIFICATION_FAILED'
    );
  }

  const existing = await prisma.webAuthnCredential.findUnique({
    where: { credentialID: info.credential.id },
    select: { id: true },
  });
  if (existing) {
    throw ApiError.conflict(
      'This passkey is already registered',
      'CREDENTIAL_IN_USE'
    );
  }

  const credential = await prisma.webAuthnCredential.create({
    data: {
      credentialID: info.credential.id,
      userId,
      publicKey: toBase64URL(info.credential.publicKey),
      counter: info.credential.counter,
      transports: serializeTransports(
        response.response.transports ?? info.credential.transports
      ),
      deviceType: info.credentialDeviceType,
      backedUp: info.credentialBackedUp,
    },
    select: {
      id: true,
      credentialID: true,
      transports: true,
      deviceType: true,
      backedUp: true,
      createdAt: true,
    },
  });

  return {
    verified: true,
    credential: {
      ...credential,
      transports: parseTransports(credential.transports),
    },
  };
};

const authenticationOptions = async (email) => {
  let userId = null;
  let allowCredentials;

  if (email) {
    const user = await prisma.user.findUnique({
      where: { email },
      select: {
        id: true,
        credentials: {
          select: { credentialID: true, transports: true },
        },
      },
    });
    if (user) {
      userId = user.id;
      if (user.credentials.length > 0) {
        allowCredentials = user.credentials.map(credentialDescriptor);
      }
    }
  }

  // No allowCredentials means the client uses a discoverable (resident) passkey.
  const options = await generateAuthenticationOptions({
    rpID: config.webauthn.rpID,
    userVerification,
    ...(allowCredentials ? { allowCredentials } : {}),
  });

  const challengeId = await createChallenge({
    challenge: options.challenge,
    type: CHALLENGE_TYPE.AUTHENTICATION,
    userId,
  });

  return { challengeId, options };
};

const authenticate = async ({ challengeId, response }) => {
  const challenge = await consumeChallenge({
    id: challengeId,
    type: CHALLENGE_TYPE.AUTHENTICATION,
  });

  const stored = await prisma.webAuthnCredential.findUnique({
    where: { credentialID: response.id },
    select: {
      id: true,
      userId: true,
      publicKey: true,
      counter: true,
      transports: true,
    },
  });
  if (!stored) {
    throw ApiError.unauthorized(
      'Unknown passkey',
      'WEBAUTHN_UNKNOWN_CREDENTIAL'
    );
  }
  if (challenge.userId && challenge.userId !== stored.userId) {
    throw ApiError.unauthorized(
      'Passkey does not belong to this account',
      'WEBAUTHN_CREDENTIAL_MISMATCH'
    );
  }

  let verification;
  try {
    verification = await verifyAuthenticationResponse({
      response,
      expectedChallenge: challenge.challenge,
      expectedOrigin: config.webauthn.origins,
      expectedRPID: config.webauthn.rpID,
      credential: {
        id: stored.credentialID,
        publicKey: fromBase64URL(stored.publicKey),
        counter: stored.counter,
        transports: parseTransports(stored.transports),
      },
      requireUserVerification: config.webauthn.requireUserVerification,
    });
  } catch (error) {
    throw ApiError.unauthorized(
      'Passkey authentication could not be verified',
      'WEBAUTHN_VERIFICATION_FAILED',
      { reason: error.message }
    );
  }

  if (!verification.verified) {
    throw ApiError.unauthorized(
      'Passkey authentication could not be verified',
      'WEBAUTHN_VERIFICATION_FAILED'
    );
  }

  const { newCounter, credentialDeviceType, credentialBackedUp } =
    verification.authenticationInfo;
  await prisma.webAuthnCredential.update({
    where: { id: stored.id },
    data: {
      counter: newCounter,
      lastUsedAt: new Date(),
      deviceType: credentialDeviceType,
      backedUp: credentialBackedUp,
    },
  });

  const user = await prisma.user.findUnique({
    where: { id: stored.userId },
    select: publicUserSelect,
  });
  if (!user) {
    throw ApiError.unauthorized('Account no longer exists', 'AUTH_INVALID');
  }

  return { user, token: signToken(user.id) };
};

module.exports = {
  CHALLENGE_TYPE,
  registrationOptions,
  registerCredential,
  authenticationOptions,
  authenticate,
};
