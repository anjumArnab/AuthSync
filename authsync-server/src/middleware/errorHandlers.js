function notFound(req, res) {
  res.status(404).json({
    error: 'Not Found',
    message: 'Endpoint not found',
  });
}

// eslint-disable-next-line no-unused-vars
function errorHandler(error, req, res, next) {
  console.error('Unhandled error:', error);
  res.status(500).json({
    error: 'Internal Server Error',
    message: 'Something went wrong!',
  });
}

module.exports = { notFound, errorHandler };
