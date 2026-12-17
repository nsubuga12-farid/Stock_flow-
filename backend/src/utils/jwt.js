const jwt = require('jsonwebtoken');
const config = require('../config');

const options = {
  issuer: 'task-api',
  audience: 'task-api-client',
};

const signToken = (userId) =>
  jwt.sign({ sub: userId }, config.jwt.secret, {
    ...options,
    expiresIn: config.jwt.expiresIn,
  });

const verifyToken = (token) => jwt.verify(token, config.jwt.secret, options);

module.exports = { signToken, verifyToken };
