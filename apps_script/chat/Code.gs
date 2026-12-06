/**
 * Máy chủ chat cho app Học Trung Anh — chạy bằng Google Apps Script của CHỦ (Kan).
 * Tin nhắn lưu trong Google Sheet này, ảnh lưu trong thư mục Drive "HocTrungAnh Chat".
 *
 * CÀI ĐẶT (1 lần):
 *  1. Mở Google Sheet mới → Tiện ích mở rộng → Apps Script → dán toàn bộ file này → Lưu.
 *  2. Chọn hàm `setup` → Chạy → cấp quyền. Xem tab "Members": dòng đầu là bạn (owner) kèm MÃ.
 *  3. Triển khai → Triển khai mới → Loại: Ứng dụng web → Thực thi với tư cách: Tôi →
 *     Ai có quyền truy cập: Bất kỳ ai → Triển khai → sao chép URL (…/exec).
 *  4. Trong app: Trang chủ → Chat nhóm → dán URL + MÃ của bạn.
 *  Thêm người: trong app (bạn là owner) bấm "Thêm thành viên" → gửi mã cho họ. Xoá người: đổi cột active thành FALSE.
 */

const SHEET_MEMBERS = 'Members', SHEET_MSG = 'Messages', SHEET_ROOMS = 'Rooms';
const MSG_COLS = ['id', 'room', 'ts', 'from', 'name', 'type', 'text', 'pinyin', 'vi', 'replyTo', 'pinned', 'reactions', 'deleted', 'fileId', 'edited'];

function setup() {
  const ss = SpreadsheetApp.getActive();
  const mk = (n, cols) => {
    let sh = ss.getSheetByName(n);
    if (!sh) sh = ss.insertSheet(n);
    if (sh.getLastRow() === 0) sh.appendRow(cols);
    sh.setFrozenRows(1);
    return sh;
  };
  const mem = mk(SHEET_MEMBERS, ['code', 'name', 'role', 'active', 'created', 'lastSeen']);
  mk(SHEET_MSG, MSG_COLS);
  const rooms = mk(SHEET_ROOMS, ['id', 'name', 'created']);
  if (rooms.getLastRow() < 2) rooms.appendRow(['chung', 'Phòng chung', new Date()]);
  if (mem.getLastRow() < 2) mem.appendRow([newCode_(), 'Kan', 'owner', true, new Date(), '']);
  folder_();
  Logger.log('Mã owner: ' + mem.getRange(2, 1).getValue());
}

function newCode_() {
  const a = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  let s = '';
  for (let i = 0; i < 12; i++) s += a[Math.floor(Math.random() * a.length)];
  return s;
}

function folder_() {
  const p = PropertiesService.getScriptProperties();
  let id = p.getProperty('folderId');
  if (id) {
    try { return DriveApp.getFolderById(id); } catch (e) {}
  }
  const f = DriveApp.createFolder('HocTrungAnh Chat');
  p.setProperty('folderId', f.getId());
  return f;
}

function json_(o) {
  return ContentService.createTextOutput(JSON.stringify(o)).setMimeType(ContentService.MimeType.JSON);
}

function member_(code) {
  if (!code) return null;
  const sh = SpreadsheetApp.getActive().getSheetByName(SHEET_MEMBERS);
  const v = sh.getDataRange().getValues();
  for (let i = 1; i < v.length; i++) {
    if (String(v[i][0]) === String(code) && v[i][3] !== false && String(v[i][3]).toUpperCase() !== 'FALSE') {
      sh.getRange(i + 1, 6).setValue(new Date());
      return { row: i + 1, code: v[i][0], name: v[i][1], role: v[i][2] };
    }
  }
  return null;
}

function doGet() {
  return json_({ ok: true, app: 'hoc_trung_anh_chat' });
}

function doPost(e) {
  let req;
  try { req = JSON.parse(e.postData.contents); } catch (err) { return json_({ ok: false, error: 'Dữ liệu không hợp lệ' }); }
  const me = member_(req.code);
  if (!me) return json_({ ok: false, error: 'Mã không đúng hoặc đã bị chủ thu hồi' });
  try {
    const out = handle_(req, me);
    return json_(Object.assign({ ok: true }, out));
  } catch (err) {
    return json_({ ok: false, error: String(err) });
  }
}

function msgObj_(r) {
  const o = {};
  MSG_COLS.forEach((c, i) => (o[c] = r[i]));
  o.ts = Number(o.ts);
  o.pinned = o.pinned === true || String(o.pinned).toUpperCase() === 'TRUE';
  o.deleted = o.deleted === true || String(o.deleted).toUpperCase() === 'TRUE';
  try { o.reactions = o.reactions ? JSON.parse(o.reactions) : {}; } catch (e) { o.reactions = {}; }
  if (o.deleted) { o.text = ''; o.pinyin = ''; o.vi = ''; o.fileId = ''; }
  return o;
}

function findRow_(sh, id) {
  const ids = sh.getRange(2, 1, Math.max(sh.getLastRow() - 1, 1), 1).getValues();
  for (let i = ids.length - 1; i >= 0; i--) if (String(ids[i][0]) === String(id)) return i + 2;
  return -1;
}

function handle_(req, me) {
  const ss = SpreadsheetApp.getActive();
  const msg = ss.getSheetByName(SHEET_MSG);
  switch (req.action) {
    case 'join': {
      const rooms = ss.getSheetByName(SHEET_ROOMS).getDataRange().getValues().slice(1).map(r => ({ id: r[0], name: r[1] }));
      return { name: me.name, role: me.role, rooms: rooms };
    }
    case 'list': {
      // tin mới hơn `since` (ms) trong phòng, kèm các tin đã sửa (ghim / cảm xúc / xoá) sau `since`
      const since = Number(req.since || 0);
      const n = msg.getLastRow() - 1;
      if (n < 1) return { messages: [], now: Date.now() };
      const start = Math.max(2, msg.getLastRow() - 1999); // tối đa 2000 tin gần nhất
      const v = msg.getRange(start, 1, msg.getLastRow() - start + 1, MSG_COLS.length).getValues();
      const out = [];
      v.forEach(r => {
        if (String(r[1]) !== String(req.room || 'chung')) return;
        const ts = Number(r[2]), ed = Number(r[14] || 0);
        if (ts > since || ed > since) out.push(msgObj_(r));
      });
      return { messages: out, now: Date.now() };
    }
    case 'send': {
      const lock = LockService.getScriptLock();
      lock.waitLock(10000);
      try {
        let fileId = '';
        if (req.fileB64) {
          const blob = Utilities.newBlob(Utilities.base64Decode(req.fileB64), req.mime || 'image/jpeg', req.fileName || ('anh_' + Date.now() + '.jpg'));
          fileId = folder_().createFile(blob).getId();
        }
        const now = Date.now();
        const id = now + '_' + Math.floor(Math.random() * 1e6);
        msg.appendRow([id, req.room || 'chung', now, me.code === req.code ? me.name + '|' + me.row : me.name, me.name, req.type || 'text',
          req.text || '', req.pinyin || '', req.vi || '', req.replyTo || '', false, '{}', false, fileId, now]);
        return { id: id, ts: now };
      } finally { lock.releaseLock(); }
    }
    case 'pin':
    case 'react':
    case 'delete':
    case 'edit': {
      const lock = LockService.getScriptLock();
      lock.waitLock(10000);
      try {
        const row = findRow_(msg, req.id);
        if (row < 0) throw 'Không tìm thấy tin';
        const r = msg.getRange(row, 1, 1, MSG_COLS.length).getValues()[0];
        const own = String(r[3]).split('|')[0] === me.name;
        if (req.action === 'pin') msg.getRange(row, 11).setValue(!!req.pinned);
        if (req.action === 'react') {
          let re = {};
          try { re = JSON.parse(r[11] || '{}'); } catch (e) {}
          const list = re[req.emoji] || [];
          const i = list.indexOf(me.name);
          if (i >= 0) list.splice(i, 1); else list.push(me.name);
          if (list.length) re[req.emoji] = list; else delete re[req.emoji];
          msg.getRange(row, 12).setValue(JSON.stringify(re));
        }
        if (req.action === 'delete') {
          if (!own && me.role !== 'owner') throw 'Chỉ người gửi hoặc chủ mới xoá được';
          msg.getRange(row, 13).setValue(true);
        }
        if (req.action === 'edit') {
          if (!own) throw 'Chỉ sửa được tin của mình';
          msg.getRange(row, 7, 1, 3).setValues([[req.text || '', req.pinyin || '', req.vi || '']]);
        }
        msg.getRange(row, 15).setValue(Date.now());
        return {};
      } finally { lock.releaseLock(); }
    }
    case 'file': {
      const f = DriveApp.getFileById(req.fileId);
      if (f.getParents().next().getId() !== folder_().getId()) throw 'Không có quyền';
      const b = f.getBlob();
      return { mime: b.getContentType(), b64: Utilities.base64Encode(b.getBytes()) };
    }
    case 'members': {
      const v = ss.getSheetByName(SHEET_MEMBERS).getDataRange().getValues().slice(1);
      return { members: v.map(r => ({ name: r[1], role: r[2], active: r[3] !== false && String(r[3]).toUpperCase() !== 'FALSE', lastSeen: r[5] ? new Date(r[5]).getTime() : 0, code: me.role === 'owner' ? r[0] : '' })) };
    }
    case 'addMember': {
      if (me.role !== 'owner') throw 'Chỉ chủ mới thêm được thành viên';
      const code = newCode_();
      ss.getSheetByName(SHEET_MEMBERS).appendRow([code, String(req.name || 'Bạn mới').slice(0, 40), req.role === 'owner' ? 'owner' : 'member', true, new Date(), '']);
      return { code: code };
    }
    case 'setActive': {
      if (me.role !== 'owner') throw 'Chỉ chủ mới đổi được';
      const sh = ss.getSheetByName(SHEET_MEMBERS);
      const v = sh.getDataRange().getValues();
      for (let i = 1; i < v.length; i++) if (v[i][1] === req.name && v[i][2] !== 'owner') sh.getRange(i + 1, 4).setValue(!!req.active);
      return {};
    }
    case 'addRoom': {
      if (me.role !== 'owner') throw 'Chỉ chủ mới tạo phòng';
      const id = 'p' + Date.now();
      ss.getSheetByName(SHEET_ROOMS).appendRow([id, String(req.name || 'Phòng mới').slice(0, 40), new Date()]);
      return { id: id };
    }
  }
  throw 'Lệnh không hợp lệ';
}
