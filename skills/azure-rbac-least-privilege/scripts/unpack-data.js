#!/usr/bin/env node
const fs = require('fs');
const zlib = require('zlib');
const { defaultPermissionsGzPath, defaultPermissionsPath } = require('./lib/rbac');

try {
  const content = zlib.gunzipSync(fs.readFileSync(defaultPermissionsGzPath));
  const tempPath = `${defaultPermissionsPath}.${process.pid}.tmp`;
  fs.writeFileSync(tempPath, content);
  fs.renameSync(tempPath, defaultPermissionsPath);
  console.log(defaultPermissionsPath);
} catch (error) {
  console.error(error.message || error);
  process.exitCode = 1;
}
