#!/usr/bin/env node
// Promote an already-registered user to ADMIN.
//
// This command deliberately never creates an account and never sets a password.
// The user must have registered normally through POST /api/auth/register first.
//
//   npm run admin:promote -- real.user@yourcompany.com
const prisma = require('../src/config/database');

const USAGE = `Usage: npm run admin:promote -- <email>

Grants the ADMIN role to an existing registered user. No account is created.`;

// Never grant privileges to the old demo identities that used to be hardcoded.
const DEMO_EMAILS = new Set([
  'demo@example.com',
  'admin@example.com',
  'test@example.com',
]);

const normalizeEmail = (value) => value.trim().toLowerCase();
const isEmail = (value) => /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(value);

const fail = (message) => {
  console.error(`Error: ${message}`);
  process.exitCode = 1;
};

async function main() {
  const args = process.argv.slice(2);
  const emailArg = args.find((arg) => !arg.startsWith('-'));

  if (!emailArg) {
    console.error(USAGE);
    process.exitCode = 1;
    return;
  }

  const email = normalizeEmail(emailArg);

  if (!isEmail(email)) {
    fail(`Invalid email address: ${emailArg}`);
    return;
  }

  if (DEMO_EMAILS.has(email)) {
    fail('Refusing to promote a demo account. Use a real registered user.');
    return;
  }

  const user = await prisma.user.findUnique({
    where: { email },
    select: { id: true, email: true, name: true, role: true },
  });

  if (!user) {
    fail(
      `No registered user found for ${email}. Have them register first via POST /api/auth/register.`
    );
    return;
  }

  if (user.role === 'ADMIN') {
    console.log(`${user.email} is already an ADMIN. No changes made.`);
    return;
  }

  const promoted = await prisma.user.update({
    where: { id: user.id },
    data: { role: 'ADMIN' },
    select: { id: true, email: true, name: true, role: true },
  });

  console.log(`Promoted ${promoted.name} <${promoted.email}> to ADMIN.`);
}

main()
  .catch((error) => {
    console.error(`Promotion failed: ${error.message}`);
    process.exitCode = 1;
  })
  .finally(() => prisma.$disconnect());
