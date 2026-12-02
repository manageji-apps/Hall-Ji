// Runs Code.gs against an in-memory mock of Google's services.   node google-apps-script/test.js
const fs = require('fs');
const vm = require('vm');
const crypto = require('crypto');
const path = require('path');

class Range {
  constructor(sh, r, c, nr, nc) { Object.assign(this, { sh, r, c, nr, nc }); }
  getValues() { const o = []; for (let i = 0; i < this.nr; i++) { const row = []; for (let j = 0; j < this.nc; j++) row.push(this.sh.get(this.r + i, this.c + j)); o.push(row); } return o; }
  setValues(v) { for (let i = 0; i < v.length; i++) for (let j = 0; j < v[i].length; j++) this.sh.set(this.r + i, this.c + j, v[i][j]); return this; }
  setValue(v) { this.sh.set(this.r, this.c, v); return this; }
  setNumberFormat() { return this; }
  setFontWeight() { return this; }
}
class Sheet {
  constructor(name) { this.name = name; this.cells = {}; }
  get(r, c) { const v = this.cells[r + ',' + c]; return v === undefined ? '' : v; }
  set(r, c, v) { this.cells[r + ',' + c] = String(v); }
  getRange(r, c, nr = 1, nc = 1) { return new Range(this, r, c, nr, nc); }
  getLastRow() { let m = 0; for (const k of Object.keys(this.cells)) if (this.cells[k] !== '') m = Math.max(m, +k.split(',')[0]); return m; }
  getMaxRows() { return 1000; }
  setFrozenRows() {}
}
const sheets = [new Sheet('Sheet1')];
const store = {};
const ctx = {
  console, JSON, Math, Date, String, Number, Object, Array, Error,
  SpreadsheetApp: { getActiveSpreadsheet: () => ({
    getSheetByName: n => sheets.find(s => s.name === n) || null,
    insertSheet: n => { const s = new Sheet(n); sheets.push(s); return s; },
    getSheets: () => sheets,
    deleteSheet: s => sheets.splice(sheets.indexOf(s), 1),
  }) },
  PropertiesService: { getScriptProperties: () => ({
    getProperty: k => (k in store ? store[k] : null),
    getProperties: () => ({ ...store }),
    setProperty: (k, v) => { store[k] = String(v); },
    setProperties: o => { for (const k in o) store[k] = String(o[k]); },
  }) },
  LockService: { getScriptLock: () => ({ waitLock() {}, releaseLock() {} }) },
  Utilities: {
    getUuid: () => crypto.randomUUID(),
    computeDigest: (_a, s) => Array.from(crypto.createHash('sha256').update(s).digest()).map(x => (x > 127 ? x - 256 : x)),
    DigestAlgorithm: { SHA_256: 1 }, Charset: { UTF_8: 1 },
  },
  ContentService: { createTextOutput: s => ({ text: s, setMimeType() { return this; } }), MimeType: { JSON: 1 } },
};
vm.createContext(ctx);
vm.runInContext(fs.readFileSync(path.join(__dirname, 'Code.gs'), 'utf8'), ctx);

const call = req => JSON.parse(ctx.doPost({ postData: { contents: JSON.stringify(req) } }).text);
let failed = 0;
const ok = (cond, msg) => { if (cond) console.log('  ok   ' + msg); else { failed++; console.log('  FAIL ' + msg); } };

let n = 0;
const rec = (type, id, data, o = {}) => ({ id, type, data, version: 1, updatedAt: new Date(Date.now() + ++n).toISOString(), by: 'x', deleted: false, hash: crypto.randomBytes(6).toString('hex'), lineage: [], ...o });
const types = r => r.records.map(x => x.type);
const ids = r => r.records.map(x => x.id);


console.log('setup');
let r = call({ action: 'init', orgName: 'Grace Org', mobile: '9876543210', name: 'Super Admin' });
ok(r.ok && r.orgCode.length === 8 && r.adminToken, 'admin creates the organisation');
const A = { mobile: '9876543210', deviceId: 'adm', token: r.adminToken };
const CODE = r.orgCode;
ok(!call({ action: 'init', orgName: 'Other', mobile: '9876543210' }).ok, 'second init is refused');
ok(['Units', 'Halls', 'Enquiries', 'Bookings', 'Services', 'Payments', 'Users', 'Devices'].every(t => sheets.some(s => s.name === t)) && !sheets.some(s => s.name === 'Sheet1'), 'one tab per record type, default Sheet1 removed');

function newUser(mobile, deviceId, name) {
  call({ action: 'join', orgCode: CODE, mobile, name, deviceId });
  call({ action: 'approve', ...A, deviceId });
  const t = call({ action: 'status', orgCode: CODE, mobile, deviceId }).token;
  return { mobile, deviceId, token: t };
}
function access(u, roles, scope) { return call({ action: 'setAccess', ...A, targetMobile: u.mobile, roles, scope }); }
const sync = (u, changes = [], since = 0) => call({ action: 'sync', ...u, since, changes });

console.log('login and approval');
ok(!call({ action: 'join', orgCode: 'WRONG', mobile: '9000000001', name: 'X', deviceId: 'dx' }).ok, 'wrong organisation code rejected');
ok(call({ action: 'join', orgCode: CODE, mobile: '+91 90000 00001', name: 'Asha', deviceId: 'd1' }).status === 'pending', 'user requests access');
ok(call({ action: 'sync', mobile: '9000000001', deviceId: 'd1', token: 'guess', since: 0 }).code === 'DENIED', 'pending phone cannot sync');
ok(call({ action: 'approve', mobile: '9000000001', deviceId: 'd1', token: 'x' }).code === 'DENIED', 'a user cannot approve');
ok(call({ action: 'approve', ...A, deviceId: 'd1' }).ok, 'admin approves');
const U1tok = call({ action: 'status', orgCode: CODE, mobile: '9000000001', deviceId: 'd1' });
ok(U1tok.status === 'approved' && U1tok.token, 'the device receives its token');
ok(!call({ action: 'status', orgCode: CODE, mobile: '9000000001', deviceId: 'd1' }).token, 'token is handed over only once');
const U1 = { mobile: '9000000001', deviceId: 'd1', token: U1tok.token };

console.log('one user per role');
const ROLES = ['org_admin', 'manager', 'clerk', 'accountant', 'customer'];
const READ_OF = {hall: ['org_admin', 'manager', 'clerk', 'accountant', 'customer'], enquiry: ['org_admin', 'manager', 'clerk', 'accountant'], booking: ['org_admin', 'manager', 'clerk', 'accountant', 'customer'], service: ['org_admin', 'manager', 'clerk', 'accountant', 'customer'], payment: ['org_admin', 'manager', 'clerk', 'accountant', 'customer']};
const WRITE_OF = {hall: ['org_admin', 'manager'], enquiry: ['org_admin', 'manager', 'clerk'], booking: ['org_admin', 'manager', 'clerk'], service: ['org_admin', 'manager', 'clerk'], payment: ['org_admin', 'manager', 'clerk', 'accountant']};
const READ_ALL_OF = {booking: ['org_admin', 'manager', 'clerk', 'accountant'], service: ['org_admin', 'manager', 'clerk', 'accountant'], payment: ['org_admin', 'manager', 'clerk', 'accountant']};
const SCOPED_T = ['hall', 'enquiry', 'booking', 'service', 'payment'];
const OWN_T = ['booking', 'service', 'payment'];
const ALL_UNITS_OF = {hall: ['manager', 'clerk', 'accountant'], enquiry: ['manager', 'clerk', 'accountant'], booking: ['manager', 'clerk', 'accountant'], service: ['manager', 'clerk', 'accountant'], payment: ['manager', 'clerk', 'accountant']};
const SAMPLE = {hall: {"name": "Grand Hall", "capacity": 500, "acType": "AC", "rooms": 6, "morningRate": 40000, "eveningRate": 50000, "fullRate": 80000, "status": "Active"}, enquiry: {"customer": "Suresh Rao", "mobile": "9555555591", "function": "Wedding", "dateWanted": "2030-02-14", "session": "Full day", "guests": 400, "status": "New"}, booking: {"no": "HAL-2026-0001", "customer": "Suresh Rao", "mobile": "9555555591", "function": "Wedding", "date": "2030-02-14", "session": "Full day", "hallName": "Grand Hall", "guests": 400, "hallRent": 80000, "services": 0, "total": 80000, "paid": 0, "balance": 80000, "status": "Tentative", "holdUntil": "2030-01-20"}, service: {"bookingName": "HAL-2026-0001 - Suresh Rao", "kind": "Catering", "vendor": "Sri Caterers", "description": "Veg meals", "amount": 120000}, payment: {"no": "RCT-2026-0001", "bookingName": "HAL-2026-0001 - Suresh Rao", "kind": "Advance", "amount": 20000, "mode": "UPI", "date": "2026-11-25"}};
const ORG_ADMIN = 'org_admin';

const unitRec = rec('unit', 'u1', { name: 'Main branch' });
const unitRec2 = rec('unit', 'u2', { name: 'Other branch' });
ok(sync(A, [unitRec, unitRec2]).accepted.length === 2, 'admin creates two units');
const users = {};
ROLES.forEach((role, i) => { users[role] = newUser('90000001' + String(i).padStart(2, '0'), 'dr' + i, 'User ' + role); access(users[role], [role], ['u1']); });
const types_ = Object.keys(SAMPLE);
const made = {};
types_.forEach(t => { made[t] = rec(t, 'id-' + t, { ...SAMPLE[t], ...(SCOPED_T.includes(t) ? { unitId: 'u1' } : {}) }, { by: '9876543210' }); });
r = sync(A, types_.map(t => made[t]));
ok(r.ok && r.accepted.length === types_.length, 'admin stores one record of every type');
const has = (res, t) => res.records.map(x => x.id).includes('id-' + t);
const seesAllUnits = (role, t) => role === ORG_ADMIN || role === 'auditor' || (ALL_UNITS_OF[t] || []).includes(role);

console.log('every role receives exactly the record types it may read');
for (const role of ROLES) {
  const res = sync(users[role]);
  const bad = [];
  for (const t of types_) {
    const canRead = READ_OF[t] === null || READ_OF[t].includes(role);
    const all = !READ_ALL_OF[t] || READ_ALL_OF[t].includes(role);
    const want = canRead && all;
    if (has(res, t) !== want) bad.push(t + (want ? ' (missing)' : ' (leaked)'));
  }
  ok(bad.length === 0, role + ' receives the right record types' + (bad.length ? ': ' + bad.join(', ') : ''));
}

console.log('every role may write exactly the record types it is allowed to');
for (const role of ROLES) {
  const bad = [];
  for (const t of types_) {
    const canWrite = WRITE_OF[t] === null || WRITE_OF[t].includes(role);
    const canSee = READ_OF[t] === null || READ_OF[t].includes(role);
    const mine = rec(t, 'w-' + role + '-' + t, { ...SAMPLE[t], ...(SCOPED_T.includes(t) ? { unitId: 'u1' } : {}), mobile: users[role].mobile }, { by: users[role].mobile });
    const got = sync(users[role], [mine]).accepted.length === 1;
    if (got !== canWrite) bad.push(t + (canWrite ? ' (refused)' : ' (accepted)'));
  }
  ok(bad.length === 0, role + ' writes only what its role allows' + (bad.length ? ': ' + bad.join(', ') : ''));
}

console.log('unit scope');
const scopedType = SCOPED_T[0];
if (scopedType) {
  const outside = rec(scopedType, 'out-1', { ...SAMPLE[scopedType], unitId: 'u2' }, { by: '9876543210' });
  sync(A, [outside]);
  const writer = ROLES.find(role => !seesAllUnits(role, scopedType) && (READ_OF[scopedType] === null || READ_OF[scopedType].includes(role)) && (!READ_ALL_OF[scopedType] || READ_ALL_OF[scopedType].includes(role)) && (WRITE_OF[scopedType] === null || WRITE_OF[scopedType].includes(role)));
  if (writer) {
    ok(!sync(users[writer]).records.map(x => x.id).includes('out-1'), writer + ' does not receive records of a unit they are not assigned to');
    ok(sync(users[writer], [rec(scopedType, 'out-2', { ...SAMPLE[scopedType], unitId: 'u2' }, { by: users[writer].mobile })]).accepted.length === 0, writer + ' cannot write into a unit they are not assigned to');
    access(users[writer], [writer], ['u1', 'u2']);
    ok(sync(users[writer]).records.map(x => x.id).includes('out-1'), 'assigning the unit makes its records visible');
    access(users[writer], [writer], ['u1']);
  }
}

console.log('approvals can only be given by the right roles');
{
  const tp = 'payment', base_ = { ...SAMPLE[tp], ...(SCOPED_T.includes(tp) ? { unitId: 'u1' } : {}) };
  const okRole = ['org_admin', 'manager'][0];
  const badRole = ROLES.find(x => !['org_admin', 'manager'].includes(x) && x !== ORG_ADMIN && (WRITE_OF[tp] === null || WRITE_OF[tp].includes(x)) && (READ_OF[tp] === null || READ_OF[tp].includes(x)) && (!READ_ALL_OF[tp] || READ_ALL_OF[tp].includes(x)));
  const rid = 'g0';
  const first = rec(tp, rid, { ...base_, kind: '__start__' }, { by: '9876543210' });
  sync(A, [first]);
  const nextFor = role => rec(tp, rid, { ...base_, mobile: users[role].mobile, kind: 'Refund' }, { version: 2, lineage: [first.hash] });
  if (badRole) ok(sync(users[badRole], [nextFor(badRole)]).accepted.length === 0, badRole + ' cannot set kind to Refund');
  ok(sync(users[okRole], [nextFor(okRole)]).accepted.length === 1, okRole + ' can set kind to Refund');
}

console.log('conflicts and access control');
const LWW_T = [];
const mt = types_.find(t => !LWW_T.includes(t)) || types_[0];
const baseRec = sync(A).records.find(x => x.id === 'id-' + mt);
const byA = rec(mt, 'id-' + mt, { ...baseRec.data, notes: 'A' }, { version: baseRec.version + 1, lineage: [...baseRec.lineage, baseRec.hash] });
const byB = rec(mt, 'id-' + mt, { ...baseRec.data, notes: 'B' }, { version: baseRec.version + 1, lineage: [...baseRec.lineage, baseRec.hash] });
ok(sync(A, [byA]).accepted.length === 1, 'first edit accepted');
r = sync(A, [byB]);
ok(r.conflicts && r.conflicts.length === 1, 'second edit from the same base is a conflict; nothing overwritten');
const plain = users[ROLES.find(x => x !== ORG_ADMIN)];
ok(sync(plain, [rec('settings', 'settings-1', { name: 'Hacked' })]).accepted.length === 0, 'a user cannot change organisation settings');
ok(call({ action: 'setAccess', ...plain, targetMobile: '9000000001', roles: [ORG_ADMIN] }).code === 'DENIED', 'a user cannot give roles');
ok(call({ action: 'setUserStatus', ...A, targetMobile: plain.mobile, status: 'disabled' }).ok, 'admin suspends a person (role ended)');
r = sync(plain);
ok(r.code === 'DENIED' && r.status === 'disabled', 'a suspended person is denied with the reason');
ok(!call({ action: 'join', orgCode: CODE, mobile: plain.mobile, name: 'Again', deviceId: 'dz' }).ok, 'and cannot rejoin');
call({ action: 'forceLogout', ...A });
ok(sync(users[ROLES[ROLES.length - 1]]).status === 'loggedout', 'force logout cuts every user device');
ok(call({ action: 'recover', ...A, deviceId: 'new-admin-phone' }).orgCode === CODE, 'admin key recovers the organisation on a new device');
ok(call({ action: 'recover', ...A, token: 'bad' }).code === 'DENIED', 'a wrong admin key is refused');

console.log(failed ? `\n${failed} FAILED` : '\nall passed');
process.exit(failed ? 1 : 0);
