const { z } = require('zod');

const email = z.string().trim().toLowerCase().email().max(254);

const registerSchema = z.object({
  body: z.object({
    name: z.string().trim().min(2).max(80),
    email,
    password: z.string().min(8).max(72),
  }),
});

const loginSchema = z.object({
  body: z.object({
    email,
    password: z.string().min(1).max(72),
  }),
});

module.exports = { registerSchema, loginSchema };
