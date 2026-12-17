// Helpers for the base64url representation WebAuthn uses over JSON.
const VALID_TRANSPORTS = new Set(['usb', 'nfc', 'ble', 'internal', 'hybrid']);

const toBase64URL = (bytes) => Buffer.from(bytes).toString('base64url');

const fromBase64URL = (value) => new Uint8Array(Buffer.from(value, 'base64url'));

const parseTransports = (value) => {
  if (!value) return [];
  try {
    const parsed = JSON.parse(value);
    return Array.isArray(parsed)
      ? parsed.filter((item) => VALID_TRANSPORTS.has(item))
      : [];
  } catch {
    return [];
  }
};

const serializeTransports = (value) => {
  if (!Array.isArray(value)) return null;
  const transports = value.filter((item) => VALID_TRANSPORTS.has(item));
  return transports.length > 0 ? JSON.stringify(transports) : null;
};

module.exports = {
  toBase64URL,
  fromBase64URL,
  parseTransports,
  serializeTransports,
};
