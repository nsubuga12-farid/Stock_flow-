const fs = require('fs');
const ApiError = require('../utils/ApiError');
const asyncHandler = require('../utils/asyncHandler');
const productService = require('../services/product.service');
const { removeUploadedFile } = require('../middleware/upload.middleware');

const list = asyncHandler(async (req, res) => {
  const result = await productService.list(req.validated.query);
  res.status(200).json({ success: true, ...result });
});

const create = asyncHandler(async (req, res) => {
  const product = await productService.create(req.validated.body);
  res.status(201).json({ success: true, data: { product } });
});

const getById = asyncHandler(async (req, res) => {
  const product = await productService.getById(req.validated.params.id);
  res.status(200).json({ success: true, data: { product } });
});

const update = asyncHandler(async (req, res) => {
  const product = await productService.update(
    req.validated.params.id,
    req.validated.body
  );
  res.status(200).json({ success: true, data: { product } });
});

const remove = asyncHandler(async (req, res) => {
  const product = await productService.getById(req.validated.params.id);
  await productService.remove(product.id);
  removeUploadedFile(product.imageUrl);
  res.status(204).send();
});

const scan = asyncHandler(async (req, res) => {
  const product = await productService.getByBarcode(
    req.validated.params.barcode
  );
  res.status(200).json({ success: true, data: { product } });
});

// Uploads an image and attaches it to an existing product (ADMIN only).
const uploadImage = asyncHandler(async (req, res) => {
  if (!req.file) {
    throw ApiError.badRequest(
      'An image is required in the "image" form field',
      'NO_FILE'
    );
  }

  const { id } = req.validated.params;
  const current = await productService.getById(id);
  const imageUrl = `/uploads/${req.file.filename}`;

  try {
    const product = await productService.update(id, { imageUrl });
    if (current.imageUrl && current.imageUrl !== imageUrl) {
      removeUploadedFile(current.imageUrl);
    }
    res.status(200).json({ success: true, data: { product } });
  } catch (error) {
    fs.rmSync(req.file.path, { force: true });
    throw error;
  }
});

// Uploads an image and returns its URL for use in product create/update payloads (ADMIN only).
const uploadImageOnly = asyncHandler(async (req, res) => {
  if (!req.file) {
    throw ApiError.badRequest(
      'An image is required in the "image" form field',
      'NO_FILE'
    );
  }

  res.status(201).json({
    success: true,
    data: { imageUrl: `/uploads/${req.file.filename}` },
  });
});

module.exports = {
  list,
  create,
  getById,
  update,
  remove,
  scan,
  uploadImage,
  uploadImageOnly,
};
