const fs = require('fs');
const os = require('os');
const path = require('path');
const { execSync } = require('child_process');

const dbFile = path.join(__dirname, '..', 'prisma', 'test.db');
const uploadDir = path.join(os.tmpdir(), 'inventory-api-test-uploads');

module.exports = async () => {
  for (const suffix of ['', '-journal', '-shm', '-wal']) {
    fs.rmSync(`${dbFile}${suffix}`, { force: true });
  }
  fs.rmSync(uploadDir, { recursive: true, force: true });

  execSync('npx prisma migrate deploy', {
    cwd: path.join(__dirname, '..'),
    env: { ...process.env, DATABASE_URL: 'file:./test.db' },
    stdio: 'inherit',
  });
};
