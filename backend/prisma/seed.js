// Intentionally empty: this project does not ship any demo or test data.
//
// Running `npm run seed` is safe in every environment — it performs no writes
// and creates no accounts. If you need an administrator, register a real user
// through POST /api/auth/register and then run:
//
//   npm run admin:promote -- you@yourcompany.com
//
const main = async () => {
  console.log(
    'No seed data configured. To grant admin rights to an existing account, run: npm run admin:promote -- <email>'
  );
};

main()
  .catch((error) => {
    console.error(error);
    process.exitCode = 1;
  });
