const { z } = require('zod');

// SQLite stores the role as a plain string, so only these two values are
// accepted at the API boundary (the same values enforced by requireAdmin).
const role = z.enum(['ADMIN', 'USER']);

const updateRoleSchema = z.object({
  params: z.object({
    id: z.string().min(1),
  }),
  body: z.object({
    role,
  }),
});

module.exports = { updateRoleSchema };
