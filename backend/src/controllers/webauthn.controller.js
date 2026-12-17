const asyncHandler = require('../utils/asyncHandler');
const {
  registrationOptions,
  registerCredential,
  authenticationOptions,
  authenticate,
} = require('../services/webauthn.service');

const registerOptions = asyncHandler(async (req, res) => {
  const data = await registrationOptions(req.user.id);
  res.status(200).json({ success: true, data });
});

const registerVerify = asyncHandler(async (req, res) => {
  const data = await registerCredential(req.user.id, req.validated.body);
  res.status(200).json({ success: true, data });
});

const loginOptions = asyncHandler(async (req, res) => {
  const data = await authenticationOptions(req.validated.query.email);
  res.status(200).json({ success: true, data });
});

const loginVerify = asyncHandler(async (req, res) => {
  const data = await authenticate(req.validated.body);
  res.status(200).json({ success: true, data });
});

module.exports = { registerOptions, registerVerify, loginOptions, loginVerify };
