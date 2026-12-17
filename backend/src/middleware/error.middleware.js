const ApiError = require('../utils/ApiError');

const notFoundHandler = (req, _res, next) => {
  next(
    ApiError.notFound(
      `Route ${req.method} ${req.originalUrl} does not exist`,
      'ROUTE_NOT_FOUND'
    )
  );
};

const errorHandler = (err, _req, res, _next) => {
  let statusCode = err.statusCode || 500;
  let code = err.code || 'INTERNAL_ERROR';
  let message = err.isOperational ? err.message : 'Internal server error';

  if (err.name === 'MulterError') {
    statusCode = 400;
    code = err.code === 'LIMIT_FILE_SIZE' ? 'FILE_TOO_LARGE' : 'UPLOAD_ERROR';
    message =
      err.code === 'LIMIT_FILE_SIZE'
        ? 'Image exceeds the 2 MB upload limit.'
        : err.message;
  } else if (err.code === 'P2002') {
    statusCode = 409;
    code = 'DUPLICATE_FIELD';
    message = 'A record with this value already exists.';
  } else if (err.code === 'P2025') {
    statusCode = 404;
    code = 'NOT_FOUND';
    message = 'The requested record was not found.';
  } else if (err instanceof SyntaxError && err.status === 400 && 'body' in err) {
    statusCode = 400;
    code = 'INVALID_JSON';
    message = 'Malformed JSON request body.';
  } else if (err.type === 'entity.too.large') {
    statusCode = 413;
    code = 'PAYLOAD_TOO_LARGE';
    message = 'Request body is too large.';
  }

  if (statusCode >= 500 && !err.isOperational) {
    console.error('[Unhandled error]', err);
  }

  if (res.headersSent) return;

  res.status(statusCode).json({
    success: false,
    error: {
      code,
      message,
      ...(err.details ? { details: err.details } : {}),
    },
  });
};

module.exports = { notFoundHandler, errorHandler };
