'use strict';
// Legend Craft server: accounts, shared mod files, notifications.
// No npm packages needed. Run: node server.js
const http = require('http');
const fs = require('fs');
const path = require('path');
const crypto = require('crypto');

const PORT = process.env.PORT || 3000;
const DATA_DIR = process.env.DATA_DIR || path.join(__dirname, 'data');
const FILES_DIR = path.join(DATA_DIR, 'files');
const DB_FILE = path.join(DATA_DIR, 'db.json');
const MAX_BODY = 80 * 1024 * 1024;
const MAX_FILE = 50 * 1024 * 1024;
const ALLOWED_EXT = ['jar', 'zip', 'mcpack', 'mcaddon'];
const EDITIONS = ['java', 'bedrock'];
const CATS = ['mods', 'resourcepacks', 'shaders'];

fs.mkdirSync(FILES_DIR, { recursive: true });

let db = { users: [], sessions: {}, items: [], notices: [] };
if (fs.existsSync(DB_FILE)) db = JSON.parse(fs.readFileSync(DB_FILE, 'utf8'));

function save() {
  const tmp = DB_FILE + '.tmp';
  fs.writeFileSync(tmp, JSON.stringify(db));
  fs.renameSync(tmp, DB_FILE);
}

const newId = () => crypto.randomBytes(12).toString('hex');
const hashPw = (pw, salt) => crypto.scryptSync(pw, salt, 64).toString('hex');
const safeEq = (a, b) => {
  const x = Buffer.from(a), y = Buffer.from(b);
  return x.length === y.length && crypto.timingSafeEqual(x, y);
};
const safeName = (n) => n.replace(/[\\/:*?"<>|\x00-\x1f]/g, '_').slice(0, 120);

function issue(username) {
  const token = crypto.randomBytes(32).toString('hex');
  db.sessions[token] = username;
  return token;
}
function tokenOf(req) {
  const h = req.headers.authorization || '';
  return h.startsWith('Bearer ') ? h.slice(7) : '';
}
function userFrom(req) {
  const uname = db.sessions[tokenOf(req)];
  return db.users.find((u) => u.username === uname) || null;
}
const publicUser = (u) => ({ username: u.username, name: u.name, email: u.email, avatarB64: u.avatarB64 || null });
const publicItem = (i) => ({ id: i.id, name: i.name, edition: i.edition, cat: i.cat, loader: i.loader, size: i.size, uploader: i.uploader, addedAt: i.addedAt });

function send(res, status, obj) {
  res.writeHead(status, { 'Content-Type': 'application/json; charset=utf-8' });
  res.end(JSON.stringify(obj));
}
const fail = (res, status, msg) => send(res, status, { error: msg });

function readJson(req) {
  return new Promise((resolve, reject) => {
    let size = 0;
    const chunks = [];
    req.on('data', (c) => {
      size += c.length;
      if (size > MAX_BODY) {
        reject(new Error('TOO_LARGE'));
        req.destroy();
        return;
      }
      chunks.push(c);
    });
    req.on('end', () => {
      try {
        resolve(chunks.length ? JSON.parse(Buffer.concat(chunks).toString('utf8')) : {});
      } catch (e) {
        reject(new Error('BAD_JSON'));
      }
    });
    req.on('error', reject);
  });
}

async function route(req, res, url) {
  const p = url.pathname;
  const m = req.method;

  if (m === 'GET' && p === '/') return send(res, 200, { ok: true, app: 'Legend Craft' });

  if (m === 'POST' && p === '/api/register') {
    const b = await readJson(req);
    const name = String(b.name || '').trim().slice(0, 60);
    const username = String(b.username || '').trim();
    const email = String(b.email || '').trim().toLowerCase();
    const password = String(b.password || '');
    if (!name) return fail(res, 400, 'الاسم مطلوب');
    if (!/^[A-Za-z0-9_]{3,20}$/.test(username)) return fail(res, 400, 'اسم المستخدم 3-20 حرف إنجليزي أو أرقام أو _');
    if (!/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(email)) return fail(res, 400, 'بريد إلكتروني غير صحيح');
    if (password.length < 6) return fail(res, 400, 'كلمة السر 6 أحرف على الأقل');
    if (db.users.some((u) => u.username.toLowerCase() === username.toLowerCase())) return fail(res, 409, 'اسم المستخدم مستخدم بالفعل');
    if (db.users.some((u) => u.email === email)) return fail(res, 409, 'البريد مسجل بالفعل');
    const salt = crypto.randomBytes(16).toString('hex');
    const user = { username, name, email, salt, hash: hashPw(password, salt), avatarB64: b.avatarB64 || null };
    db.users.push(user);
    const token = issue(username);
    save();
    return send(res, 201, { token, user: publicUser(user) });
  }

  if (m === 'POST' && p === '/api/login') {
    const b = await readJson(req);
    const key = String(b.id || '').trim().toLowerCase();
    const u = db.users.find((x) => x.username.toLowerCase() === key || x.email === key);
    if (!u || !safeEq(hashPw(String(b.password || ''), u.salt), u.hash)) return fail(res, 401, 'بيانات الدخول غير صحيحة');
    const token = issue(u.username);
    save();
    return send(res, 200, { token, user: publicUser(u) });
  }

  const me = userFrom(req);
  if (!me) return fail(res, 401, 'سجل الدخول أولاً');

  if (m === 'POST' && p === '/api/logout') {
    delete db.sessions[tokenOf(req)];
    save();
    return send(res, 200, { ok: true });
  }

  if (m === 'GET' && p === '/api/me') return send(res, 200, publicUser(me));

  if (m === 'PUT' && p === '/api/me') {
    const b = await readJson(req);
    if (typeof b.name === 'string' && b.name.trim()) me.name = b.name.trim().slice(0, 60);
    if (typeof b.avatarB64 === 'string') me.avatarB64 = b.avatarB64 || null;
    save();
    return send(res, 200, publicUser(me));
  }

  if (m === 'GET' && p === '/api/items') {
    const edition = url.searchParams.get('edition');
    const cat = url.searchParams.get('cat');
    const list = db.items
      .filter((i) => i.edition === edition && i.cat === cat)
      .sort((a, b) => b.addedAt - a.addedAt)
      .map(publicItem);
    return send(res, 200, list);
  }

  if (m === 'POST' && p === '/api/items') {
    const b = await readJson(req);
    if (!EDITIONS.includes(b.edition) || !CATS.includes(b.cat)) return fail(res, 400, 'قسم غير صحيح');
    const name = safeName(String(b.name || '').trim());
    const ext = path.extname(name).slice(1).toLowerCase();
    if (!ALLOWED_EXT.includes(ext)) return fail(res, 400, 'نوع الملف غير مدعوم');
    const buf = Buffer.from(String(b.dataB64 || ''), 'base64');
    if (!buf.length) return fail(res, 400, 'الملف فارغ');
    if (buf.length > MAX_FILE) return fail(res, 413, 'الحد الأقصى 50 ميغابايت');
    const item = {
      id: newId(), name, edition: b.edition, cat: b.cat,
      loader: typeof b.loader === 'string' ? b.loader : null,
      size: buf.length, uploader: me.username, addedAt: Date.now(),
    };
    fs.writeFileSync(path.join(FILES_DIR, item.id), buf);
    db.items.push(item);
    const now = Date.now();
    for (const u of db.users) {
      if (u.username === me.username) continue;
      db.notices.push({ id: newId(), owner: u.username, title: 'ملف جديد', body: `${me.name} رفع: ${name}`, at: now, read: false });
    }
    save();
    return send(res, 201, publicItem(item));
  }

  const fileMatch = p.match(/^\/api\/items\/([a-f0-9]+)\/file$/);
  if (m === 'GET' && fileMatch) {
    const item = db.items.find((i) => i.id === fileMatch[1]);
    if (!item) return fail(res, 404, 'الملف غير موجود');
    const fp = path.join(FILES_DIR, item.id);
    res.writeHead(200, {
      'Content-Type': 'application/octet-stream',
      'Content-Length': fs.statSync(fp).size,
      'Content-Disposition': `attachment; filename*=UTF-8''${encodeURIComponent(item.name)}`,
    });
    return fs.createReadStream(fp).pipe(res);
  }

  const itemMatch = p.match(/^\/api\/items\/([a-f0-9]+)$/);
  if (m === 'DELETE' && itemMatch) {
    const item = db.items.find((i) => i.id === itemMatch[1]);
    if (!item) return fail(res, 404, 'الملف غير موجود');
    if (item.uploader !== me.username) return fail(res, 403, 'لا يمكنك حذف ملف غيرك');
    fs.rmSync(path.join(FILES_DIR, item.id), { force: true });
    db.items = db.items.filter((i) => i !== item);
    save();
    return send(res, 200, { ok: true });
  }

  if (m === 'GET' && p === '/api/notifications') {
    const list = db.notices.filter((n) => n.owner === me.username).sort((a, b) => b.at - a.at).slice(0, 200);
    return send(res, 200, {
      items: list.map((n) => ({ id: n.id, title: n.title, body: n.body, at: n.at, read: n.read })),
      unread: list.filter((n) => !n.read).length,
    });
  }

  if (m === 'POST' && p === '/api/notifications/read') {
    db.notices.forEach((n) => { if (n.owner === me.username) n.read = true; });
    save();
    return send(res, 200, { ok: true });
  }

  if (m === 'DELETE' && p === '/api/notifications') {
    db.notices = db.notices.filter((n) => n.owner !== me.username);
    save();
    return send(res, 200, { ok: true });
  }

  return fail(res, 404, 'not found');
}

http
  .createServer((req, res) => {
    const url = new URL(req.url, 'http://localhost');
    route(req, res, url).catch((e) => {
      if (res.headersSent) return;
      if (e.message === 'TOO_LARGE') return fail(res, 413, 'الطلب كبير جداً');
      if (e.message === 'BAD_JSON') return fail(res, 400, 'بيانات غير صالحة');
      console.error(e);
      fail(res, 500, 'خطأ في السيرفر');
    });
  })
  .listen(PORT, () => console.log(`Legend Craft server on port ${PORT}`));
