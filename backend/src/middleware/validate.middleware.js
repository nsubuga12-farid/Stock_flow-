const ApiError = require('../utils/ApiError');

const validate = (schema) => (req, _res, next) => {
  const result = schema.safeParse({
    body: req.body,
    params: req.params,
    query: req.query,
  });

  if (!result.success) {
    const issues = result.error.issues.map((issue) => ({
      field: issue.path.join('.') || 'request',
      message: issue.message,
    }));
    return next(
      ApiError.badRequest('Request validation failed', 'VALIDATION_ERROR', {
        issues,
      })
    );
  }

  req.validated = result.data;
  next();
};

module.exports = { validate };
