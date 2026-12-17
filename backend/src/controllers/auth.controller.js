const asyncHandler = require('../utils/asyncHandler');
const { register, login, getMe } = require('../services/auth.service');

const registerUser = asyncHandler(async (req, res) => {
  const data = await register(req.validated.body);
  res.status(201).json({ success: true, data });
});

const loginUser = asyncHandler(async (req, res) => {
  const data = await login(req.validated.body);
  res.status(200).json({ success: true, data });
});

const me = asyncHandler(async (req, res) => {
  const user = await getMe(req.user.id);
  res.status(200).json({ success: true, data: { user } });
});

module.exports = { registerUser, loginUser, me };
