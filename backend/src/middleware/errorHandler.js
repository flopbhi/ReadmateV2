const errorHandler = (err, req, res, next) => {
  console.error('Error Stack:', err.stack);
  
  let error = {
    message: err.message || 'Internal Server Error',
    statusCode: err.statusCode || 500,
    details: process.env.NODE_ENV === 'development' ? err.stack : undefined
  };

  // PostgreSQL duplicate key error (unique constraint violation)
  if (err.code === '23505') {
    error.message = 'A record with this value already exists. Please use a different value.';
    error.statusCode = 409; // Conflict
  }

  // PostgreSQL foreign key violation
  if (err.code === '23503') {
    error.message = 'Referenced record not found. The operation cannot be completed.';
    error.statusCode = 404;
  }

  // PostgreSQL not null violation
  if (err.code === '23502') {
    error.message = 'Required field is missing. Please provide all required information.';
    error.statusCode = 400;
  }

  // PostgreSQL data exception (invalid input syntax)
  if (err.code === '22P02') {
    error.message = 'Invalid data format provided. Please check your input.';
    error.statusCode = 400;
  }

  // JWT errors
  if (err.name === 'JsonWebTokenError') {
    error.message = 'Invalid authentication token. Please log in again.';
    error.statusCode = 401;
  }

  if (err.name === 'TokenExpiredError') {
    error.message = 'Authentication token has expired. Please log in again.';
    error.statusCode = 401;
  }

  // Multer file upload errors
  if (err.code === 'LIMIT_FILE_SIZE') {
    error.message = 'File too large. Maximum file size is 50MB.';
    error.statusCode = 413;
  }

  if (err.code === 'LIMIT_UNEXPECTED_FILE') {
    error.message = 'Unexpected file field. Please check your file upload.';
    error.statusCode = 400;
  }

  // Custom error types
  if (err.name === 'ValidationError') {
    error.message = 'Validation failed. Please check your input.';
    error.statusCode = 400;
  }

  // Database connection errors
  if (err.code === 'ECONNREFUSED') {
    error.message = 'Database connection failed. Please try again later.';
    error.statusCode = 503;
  }

  // Rate limiting errors
  if (err.statusCode === 429) {
    error.message = 'Too many requests. Please try again later.';
    error.statusCode = 429;
  }

  // Hide detailed error messages in production
  if (process.env.NODE_ENV === 'production') {
    if (error.statusCode >= 500) {
      error.message = 'Something went wrong. Please try again later.';
      error.details = undefined;
    }
  }

  res.status(error.statusCode).json({
    success: false,
    error: error.message,
    ...(error.details && { details: error.details }),
    ...(process.env.NODE_ENV === 'development' && { stack: err.stack })
  });
};

module.exports = errorHandler;