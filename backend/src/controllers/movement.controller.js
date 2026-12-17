const asyncHandler = require('../utils/asyncHandler');
const movementService = require('../services/movement.service');

const list = asyncHandler(async (req, res) => {
  const result = await movementService.list(req.validated.query);
  res.status(200).json({ success: true, ...result });
});

const create = asyncHandler(async (req, res) => {
  const movement = await movementService.create(req.validated.body);
  res.status(201).json({ success: true, data: { movement } });
});

const getById = asyncHandler(async (req, res) => {
  const movement = await movementService.getById(req.validated.params.id);
  res.status(200).json({ success: true, data: { movement } });
});

module.exports = { list, create, getById };
