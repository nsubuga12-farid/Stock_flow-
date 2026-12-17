const { z } = require('zod');

const idParam = z.object({ id: z.string().cuid() });
const action = z.enum(['in', 'out']);

const createMovementSchema = z.object({
  body: z.object({
    productId: z.string().cuid(),
    action,
    quantity: z.number().int().positive(),
    note: z.string().trim().max(500).nullable().optional(),
  }),
});

const listMovementsSchema = z.object({
  query: z.object({
    productId: z.string().cuid().optional(),
    action: action.optional(),
    sort: z.enum(['createdAt_asc', 'createdAt_desc']).default('createdAt_desc'),
    page: z.coerce.number().int().min(1).default(1),
    limit: z.coerce.number().int().min(1).max(100).default(20),
  }),
});

const movementIdSchema = z.object({ params: idParam });

module.exports = {
  createMovementSchema,
  listMovementsSchema,
  movementIdSchema,
};
