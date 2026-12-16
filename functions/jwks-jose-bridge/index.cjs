// jwks-rsa 4.1.0 awaits both calls. Dynamic import works even when the
// host disables require(ESM). All key handling stays in the upstream library.
exports.importJWK = async (...args) => (await import('jose-esm')).importJWK(...args);
exports.exportSPKI = async (...args) => (await import('jose-esm')).exportSPKI(...args);
