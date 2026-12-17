const { PrismaClient } = require('@prisma/client');
const { env } = require('./index');

const prisma = new PrismaClient({
  log: env === 'development' ? ['warn', 'error'] : ['error'],
});

module.exports = prisma;
