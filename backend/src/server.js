const app = require('./app');
const config = require('./config');
const prisma = require('./config/database');

const server = app.listen(config.port, () => {
  console.log(
    `Inventory API listening on http://localhost:${config.port} (${config.env})`
  );
});

const shutdown = (reason) => {
  console.log(`${reason} received, shutting down gracefully...`);
  server.close(async (error) => {
    if (error) {
      console.error(error);
      process.exit(1);
    }
    await prisma.$disconnect();
    process.exit(0);
  });

  setTimeout(() => {
    console.error('Forced shutdown after timeout');
    process.exit(1);
  }, 10000).unref();
};

process.on('SIGTERM', () => shutdown('SIGTERM'));
process.on('SIGINT', () => shutdown('SIGINT'));
process.on('unhandledRejection', (reason) => {
  console.error('Unhandled rejection:', reason);
  shutdown('unhandledRejection');
});
process.on('uncaughtException', (error) => {
  console.error('Uncaught exception:', error);
  shutdown('uncaughtException');
});
