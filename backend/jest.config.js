module.exports = {
  testEnvironment: 'node',
  setupFiles: ['<rootDir>/tests/setup.js'],
  globalSetup: '<rootDir>/tests/globalSetup.js',
  globalTeardown: '<rootDir>/tests/globalTeardown.js',
  maxWorkers: 1,
  testMatch: ['<rootDir>/tests/**/*.test.js'],
  clearMocks: true,
};
