const { z } = require('zod');

const idParam = z.object({ id: z.string().cuid() });
const name = z.string().trim().min(1).max(200);
const sku = z.string().trim().min(1).max(100);
const barcode = z.string().trim().max(100).nullable().optional();
const qty = z.number().int().min(0).optional();
const reorderLevel = z.number().int().min(0).optional();
const costPrice = z.number().min(0).optional();
const sellingPrice = z.number().min(0).optional();
const imageUrl = z.string().trim().max(500).nullable().optional();

const createProductSchema = z.object({
  body: z.object({
    name,
    sku,
    barcode,
    qty,
    reorderLevel,
    costPrice,
    sellingPrice,
    imageUrl,
  }),
});

const updateProductSchema = z.object({
  params: idParam,
  body: z
    .object({
      name: name.optional(),
      sku: sku.optional(),
      barcode,
      qty,
      reorderLevel,
      costPrice,
      sellingPrice,
      imageUrl,
    })
    .refine((value) => Object.keys(value).length > 0, {
      message: 'At least one field must be provided',
    }),
});

const listProductsSchema = z.object({
  query: z.object({
    search: z.string().trim().max(100).optional(),
    sort: z
      .enum([
        'name_asc',
        'name_desc',
        'sku_asc',
        'sku_desc',
        'qty_asc',
        'qty_desc',
      ])
      .default('name_asc'),
    page: z.coerce.number().int().min(1).default(1),
    limit: z.coerce.number().int().min(1).max(100).default(20),
  }),
});

const productIdSchema = z.object({ params: idParam });
const scanProductSchema = z.object({
  params: z.object({ barcode: z.string().trim().min(1).max(100) }),
});

module.exports = {
  createProductSchema,
  updateProductSchema,
  listProductsSchema,
  productIdSchema,
  scanProductSchema,
};
