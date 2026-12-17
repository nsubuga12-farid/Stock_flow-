const { z } = require('zod');

const email = z.string().trim().toLowerCase().email().max(254);

// The browser sends @simplewebauthn/browser JSON. We validate the outer shape and
// the fields we consume; cryptographic verification is done by the service.
const clientExtensionResults = z.object({}).passthrough().default({});

const registrationResponseSchema = z
  .object({
    id: z.string().min(1),
    rawId: z.string().min(1),
    type: z.literal('public-key'),
    authenticatorAttachment: z.string().optional(),
    clientExtensionResults,
    response: z
      .object({
        clientDataJSON: z.string().min(1),
        attestationObject: z.string().min(1),
        transports: z.array(z.string()).optional(),
      })
      .passthrough(),
  })
  .passthrough();

const authenticationResponseSchema = z
  .object({
    id: z.string().min(1),
    rawId: z.string().min(1),
    type: z.literal('public-key'),
    authenticatorAttachment: z.string().optional(),
    clientExtensionResults,
    response: z
      .object({
        clientDataJSON: z.string().min(1),
        authenticatorData: z.string().min(1),
        signature: z.string().min(1),
        userHandle: z.string().nullable().optional(),
      })
      .passthrough(),
  })
  .passthrough();

const registrationVerifySchema = z.object({
  body: z.object({
    challengeId: z.string().min(1),
    response: registrationResponseSchema,
  }),
});

const authenticationOptionsSchema = z.object({
  query: z.object({
    email: email.optional(),
  }),
});

const authenticationVerifySchema = z.object({
  body: z.object({
    challengeId: z.string().min(1),
    response: authenticationResponseSchema,
  }),
});

module.exports = {
  registrationVerifySchema,
  authenticationOptionsSchema,
  authenticationVerifySchema,
};
