// Small helpers shared by the routes: errors and input checks.
const { randomBytes } = require('crypto');

class HttpError extends Error {
  constructor(status, code, message) {
    super(message || code);
    this.status = status;
    this.code = code;
  }
}
const bad = (message) => new HttpError(400, 'invalid', message);
const notFound = () => new HttpError(404, 'not_found', 'Not found');
const denied = (message) => new HttpError(403, 'not_allowed', message);

/** Text up to max characters. Missing = '' unless required. */
function str(v, name, max, { required = false } = {}) {
  if (v === undefined || v === null) {
    if (required) throw bad(`${name} is required`);
    return '';
  }
  if (typeof v !== 'string') throw bad(`${name} must be text`);
  // Dart counts UTF-16 units and so does .length.
  if (v.length > max) throw bad(`${name} is too long`);
  if (required && !v.trim()) throw bad(`${name} is required`);
  return v;
}

function num(v, name, min, max, { nullable = false, int = false } = {}) {
  if (nullable && (v === undefined || v === null)) return null;
  if (typeof v !== 'number' || !Number.isFinite(v) || v < min || v > max
      || (int && !Number.isInteger(v))) {
    throw bad(`${name} must be a number from ${min} to ${max}`);
  }
  return v;
}

function bool(v, name) {
  if (typeof v !== 'boolean') throw bad(`${name} must be true or false`);
  return v;
}

function oneOf(v, name, list) {
  if (!list.includes(v)) throw bad(`${name} must be one of: ${list.join(', ')}`);
  return v;
}

function strList(v, name, max) {
  if (!Array.isArray(v) || v.length > max || v.some((x) => typeof x !== 'string' || x.length > 40)) {
    throw bad(`${name} must be a list of up to ${max} names`);
  }
  return v;
}

function map(v, name) {
  if (!v || typeof v !== 'object' || Array.isArray(v)) throw bad(`${name} must be an object`);
  return v;
}

/** 20 random letters and digits, like a Firestore id. */
function newId() {
  const abc = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789';
  let id = '';
  while (id.length < 20) {
    for (const b of randomBytes(32)) {
      if (b < 248 && id.length < 20) id += abc[b % 62]; // 248 = 4 * 62, no bias
    }
  }
  return id;
}

module.exports = {
  HttpError, bad, notFound, denied, str, num, bool, oneOf, strList, map, newId,
};
