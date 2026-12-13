#!/usr/bin/env node
// Minimal App Store Connect API client used by bin/deploy on Dev-1 (no Mac, no Ruby needed).
// Identical in every ~/projects/apps repository. The API key comes from the agent secret store:
//   ~/.config/agent-secrets/apple/asc.env (ASC_KEY_ID, ASC_ISSUER_ID) and AuthKey_<ASC_KEY_ID>.p8
//
// Usage:
//   bin/lib/asc.mjs app-id <bundle id>                      the app's App Store Connect id
//   bin/lib/asc.mjs latest <app id>                         "<highest build number> <newest upload epoch seconds>"
//   bin/lib/asc.mjs states <app id> <build number>          e.g. "IOS=VALID MAC_OS=PROCESSING"
//   bin/lib/asc.mjs wait <app id> <build number> <PLATFORM[,PLATFORM]> [timeout s]
//                                                            waits until those platforms are VALID
//   bin/lib/asc.mjs GET <path>                              raw JSON
import crypto from 'node:crypto';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';

const dir = process.env.APPLE_SECRETS_DIR || path.join(os.homedir(), '.config/agent-secrets/apple');
const env = Object.fromEntries(
  fs.readFileSync(path.join(dir, 'asc.env'), 'utf8').split('\n')
    .filter((l) => l.includes('='))
    .map((l) => [l.slice(0, l.indexOf('=')).trim(), l.slice(l.indexOf('=') + 1).trim()]),
);
const keyId = process.env.ASC_KEY_ID || env.ASC_KEY_ID;
const issuer = process.env.ASC_ISSUER_ID || env.ASC_ISSUER_ID;
const key = fs.readFileSync(path.join(dir, 'AuthKey_' + keyId + '.p8'));

function token() {
  const b64 = (o) => Buffer.from(JSON.stringify(o)).toString('base64url');
  const now = Math.floor(Date.now() / 1000);
  const data = b64({ alg: 'ES256', kid: keyId, typ: 'JWT' }) + '.' + b64({ iss: issuer, iat: now, exp: now + 900, aud: 'appstoreconnect-v1' });
  const sig = crypto.sign('sha256', Buffer.from(data), { key, dsaEncoding: 'ieee-p1363' }).toString('base64url');
  return data + '.' + sig;
}

async function api(p) {
  for (let attempt = 1; ; attempt++) {
    const r = await fetch('https://api.appstoreconnect.apple.com' + p, { headers: { Authorization: 'Bearer ' + token() } });
    const text = await r.text();
    if (r.ok) return JSON.parse(text);
    if (r.status >= 500 && attempt < 4) { await new Promise((res) => setTimeout(res, 10000 * attempt)); continue; }
    throw new Error('GET ' + p + ': HTTP ' + r.status + ' ' + text.slice(0, 300));
  }
}

async function states(appId, build) {
  const d = await api('/v1/builds?filter[app]=' + appId + '&filter[version]=' + encodeURIComponent(build) +
    '&fields[builds]=processingState,preReleaseVersion&include=preReleaseVersion&fields[preReleaseVersions]=platform&limit=50');
  const platforms = Object.fromEntries((d.included || []).map((i) => [i.id, i.attributes.platform]));
  return d.data.map((b) => platforms[b.relationships?.preReleaseVersion?.data?.id] + '=' + b.attributes.processingState).sort();
}

const [cmd, ...args] = process.argv.slice(2);
try {
  if (cmd === 'app-id') {
    const d = await api('/v1/apps?filter[bundleId]=' + encodeURIComponent(args[0]) + '&fields[apps]=bundleId');
    const app = d.data.find((a) => a.attributes.bundleId === args[0]);
    if (!app) throw new Error('no App Store Connect app with bundle id ' + args[0]);
    console.log(app.id);
  } else if (cmd === 'latest') {
    const d = await api('/v1/builds?filter[app]=' + args[0] + '&sort=-uploadedDate&limit=200&fields[builds]=version,uploadedDate');
    const max = Math.max(0, ...d.data.map((b) => Number.parseInt(b.attributes.version, 10) || 0));
    const newest = Math.max(0, ...d.data.map((b) => Math.floor(Date.parse(b.attributes.uploadedDate) / 1000)));
    console.log(max + ' ' + newest);
  } else if (cmd === 'states') {
    console.log((await states(args[0], args[1])).join(' '));
  } else if (cmd === 'wait') {
    const want = args[2].split(',');
    const deadline = Date.now() + 1000 * Number(args[3] || 3600);
    for (;;) {
      const s = await states(args[0], args[1]);
      console.log(new Date().toISOString().slice(11, 19) + ' ' + (s.join(' ') || 'not listed yet'));
      if (s.some((x) => /FAILED|INVALID/.test(x))) throw new Error('processing failed: ' + s.join(' '));
      if (want.every((p) => s.includes(p + '=VALID'))) break;
      if (Date.now() > deadline) throw new Error('processing did not finish in time: ' + s.join(' '));
      await new Promise((res) => setTimeout(res, 30000));
    }
  } else if (cmd === 'GET') {
    console.log(JSON.stringify(await api(args[0]), null, 2));
  } else {
    console.error('usage: bin/lib/asc.mjs app-id|latest|states|wait|GET ...');
    process.exit(2);
  }
} catch (e) {
  console.error('asc: ' + e.message);
  process.exit(1);
}
