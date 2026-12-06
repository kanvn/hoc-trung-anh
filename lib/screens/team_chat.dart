import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../data.dart';
import '../stt.dart';
import '../team_chat_api.dart';
import '../widgets.dart';

const _scriptUrl = 'https://github.com/kanvn/hoc-trung-anh/blob/nang-cap-ai-giong-500cau/apps_script/chat/Code.gs';
const _emojis = ['👍', '❤️', '😂', '😮', '😢', '🙏', '🎉', '👌'];
final _hanRe = RegExp(r'[㐀-鿿]');

/// Chat giữa các người dùng thật (tiếng Trung có pinyin, tuỳ chọn dịch), ghim, cảm xúc, ảnh, gọi video Jitsi.
/// Lưu trên Google Sheet + Drive của chủ (Apps Script).
class TeamChatScreen extends StatefulWidget {
  const TeamChatScreen({super.key});
  @override
  State<TeamChatScreen> createState() => _TeamChatScreenState();
}

class _TeamChatScreenState extends State<TeamChatScreen> {
  final s = Store.i;
  late final _url = TextEditingController(text: s.chatUrl);
  late final _code = TextEditingController(text: s.chatCode);
  final _input = TextEditingController();
  final _scroll = ScrollController();
  TeamChatApi? _api;
  List<Map<String, dynamic>> _rooms = [];
  String _room = 'chung';
  final Map<String, Map<String, dynamic>> _msgs = {};
  int _since = 0;
  Timer? _poll;
  bool _busy = false, _connecting = false, _mic = false, _pinsOpen = false;
  String? _err;
  Map<String, dynamic>? _reply;
  final Map<String, String> _viCache = {}; // id -> bản dịch AI
  final Map<String, Future<File?>> _img = {};

  bool get _connected => _api != null;

  @override
  void initState() {
    super.initState();
    if (s.chatUrl.isNotEmpty && s.chatCode.isNotEmpty) _connect(silent: true);
  }

  @override
  void dispose() {
    _poll?.cancel();
    Stt.stop();
    super.dispose();
  }

  // ---------- kết nối ----------
  Future<void> _connect({bool silent = false}) async {
    setState(() {
      _connecting = true;
      _err = null;
    });
    try {
      final api = TeamChatApi(_url.text.trim(), _code.text.trim());
      final j = await api.call('join');
      s.chatUrl = _url.text.trim();
      s.chatCode = _code.text.trim();
      s.chatName = '${j['name']}';
      s.chatRole = '${j['role']}';
      await s.saveSettings(notify: false);
      _rooms = [for (final r in (j['rooms'] as List? ?? [])) Map<String, dynamic>.from(r)];
      if (_rooms.isNotEmpty && !_rooms.any((r) => r['id'] == _room)) _room = '${_rooms.first['id']}';
      _api = api;
      _loadCache();
      await _fetch();
      _poll?.cancel();
      _poll = Timer.periodic(const Duration(seconds: 3), (_) => _fetch());
    } catch (e) {
      _err = '$e';
      _loadCache();
    }
    if (mounted) setState(() => _connecting = false);
  }

  String get _cacheKey => 'teamchat_${_room}_${s.chatUrl.hashCode}';

  void _loadCache() {
    _msgs.clear();
    _since = 0;
    try {
      final raw = s.prefs.getString(_cacheKey);
      if (raw != null) {
        for (final m in jsonDecode(raw) as List) {
          final mm = Map<String, dynamic>.from(m);
          _msgs['${mm['id']}'] = mm;
          _since = max(_since, max((mm['ts'] as num).toInt(), ((mm['edited'] ?? 0) as num).toInt()));
        }
      }
    } catch (_) {}
  }

  void _saveCache() {
    final l = _sorted;
    s.prefs.setString(_cacheKey, jsonEncode(l.length > 500 ? l.sublist(l.length - 500) : l));
  }

  List<Map<String, dynamic>> get _sorted => _msgs.values.toList()..sort((a, b) => (a['ts'] as num).compareTo(b['ts'] as num));

  bool _fetching = false;
  Future<void> _fetch() async {
    if (_api == null || _fetching) return;
    _fetching = true;
    try {
      final j = await _api!.call('list', {'room': _room, 'since': _since});
      final list = (j['messages'] as List? ?? []);
      var newMsg = false;
      for (final m in list) {
        final mm = Map<String, dynamic>.from(m);
        if (!_msgs.containsKey('${mm['id']}')) newMsg = true;
        _msgs['${mm['id']}'] = mm;
        _since = max(_since, max((mm['ts'] as num).toInt(), ((mm['edited'] ?? 0) as num).toInt()));
      }
      if (list.isNotEmpty) {
        _saveCache();
        if (mounted) setState(() => _err = null);
        if (newMsg) _toEnd();
      }
    } catch (e) {
      if (mounted && _err == null) setState(() => _err = 'Mất kết nối: $e');
    } finally {
      _fetching = false;
    }
  }

  void _toEnd() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scroll.hasClients) _scroll.animateTo(_scroll.position.maxScrollExtent + 200, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      });

  // ---------- gửi ----------
  Future<void> _send({String type = 'text', String? text, String? fileB64}) async {
    final t = (text ?? _input.text).trim();
    if (t.isEmpty && fileB64 == null) return;
    setState(() => _busy = true);
    try {
      final hasHan = _hanRe.hasMatch(t);
      var vi = '';
      if (s.chatSendVi && t.isNotEmpty && type == 'text' && s.aiOn) {
        try {
          final j = await s.ai.askJson('Dịch tin nhắn sau sang ${hasHan ? 'tiếng Việt' : 'tiếng Trung giản thể'}, tự nhiên, ngắn gọn. Trả JSON {"t":"bản dịch"}.\n$t', temperature: 0.2, cache: true);
          vi = '${j is Map ? j['t'] ?? '' : ''}';
        } catch (_) {}
      }
      await _api!.call('send', {
        'room': _room,
        'type': type,
        'text': t,
        'pinyin': hasHan ? s.autoPinyin(t) : '',
        'vi': vi,
        'replyTo': _reply?['id'] ?? '',
        if (fileB64 != null) 'fileB64': fileB64,
      });
      if (text == null) _input.clear();
      _reply = null;
      await _fetch();
      _toEnd();
    } catch (e) {
      if (mounted) toast(context, '$e');
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _sendPhoto() async {
    final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1280, imageQuality: 80);
    if (x == null) return;
    final b = await File(x.path).readAsBytes();
    await _send(type: 'image', text: _input.text.trim(), fileB64: base64Encode(b));
  }

  Future<void> _call() async {
    final id = 'HocTrungAnh-${_room}-${Random.secure().nextInt(1 << 30).toRadixString(36)}';
    final link = 'https://meet.jit.si/$id';
    await _send(type: 'call', text: link);
    await launchUrl(Uri.parse(link), mode: LaunchMode.externalApplication);
  }

  Future<void> _toggleMic() async {
    if (_mic) {
      await Stt.stop();
      setState(() => _mic = false);
      return;
    }
    setState(() => _mic = true);
    final ok = await Stt.start('zh', (t, fin) {
      if (!mounted) return;
      setState(() => _input.text = t);
      if (fin) setState(() => _mic = false);
    });
    if (!ok && mounted) setState(() => _mic = false);
  }

  // ---------- thao tác trên tin ----------
  Future<void> _act(String action, Map<String, dynamic> m, [Map<String, dynamic> extra = const {}]) async {
    try {
      await _api!.call(action, {'id': m['id'], ...extra});
      await _fetch();
    } catch (e) {
      if (mounted) toast(context, '$e');
    }
  }

  Future<void> _translate(Map<String, dynamic> m) async {
    if (!s.aiOn) {
      toast(context, 'Dịch cần AI (nhập API key, tắt chế độ không dùng AI)');
      return;
    }
    final t = '${m['text']}';
    try {
      final j = await s.ai.askJson('Dịch sang ${_hanRe.hasMatch(t) ? 'tiếng Việt' : 'tiếng Trung giản thể'} tự nhiên. Trả JSON {"t":"bản dịch"}.\n$t', temperature: 0.2, cache: true);
      setState(() => _viCache['${m['id']}'] = '${j is Map ? j['t'] ?? '' : ''}');
    } catch (e) {
      if (mounted) toast(context, '$e');
    }
  }

  bool _mine(Map<String, dynamic> m) => '${m['name']}' == s.chatName;

  void _menu(Map<String, dynamic> m) {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Wrap(spacing: 4, children: [
              for (final e in _emojis)
                IconButton(
                  onPressed: () {
                    Navigator.pop(ctx);
                    _act('react', m, {'emoji': e});
                  },
                  icon: Text(e, style: const TextStyle(fontSize: 26)),
                ),
            ]),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.reply),
              title: const Text('Trả lời'),
              onTap: () {
                Navigator.pop(ctx);
                setState(() => _reply = m);
              },
            ),
            ListTile(
              leading: Icon(m['pinned'] == true ? Icons.push_pin_outlined : Icons.push_pin),
              title: Text(m['pinned'] == true ? 'Bỏ ghim' : 'Ghim tin này'),
              onTap: () {
                Navigator.pop(ctx);
                _act('pin', m, {'pinned': m['pinned'] != true});
              },
            ),
            if ('${m['text']}'.isNotEmpty) ...[
              ListTile(
                leading: const SIcon(Ico.speaker, size: 20),
                title: const Text('Đọc to'),
                onTap: () {
                  Navigator.pop(ctx);
                  Speaker.say('${m['text']}', lang: _hanRe.hasMatch('${m['text']}') ? 'zh' : 'en');
                },
              ),
              ListTile(
                leading: const Icon(Icons.translate),
                title: const Text('Dịch tin này'),
                onTap: () {
                  Navigator.pop(ctx);
                  _translate(m);
                },
              ),
              ListTile(
                leading: const Icon(Icons.copy),
                title: const Text('Sao chép'),
                onTap: () {
                  Navigator.pop(ctx);
                  Clipboard.setData(ClipboardData(text: '${m['text']}'));
                },
              ),
            ],
            if (_mine(m) || s.chatRole == 'owner')
              ListTile(
                leading: const Icon(Icons.delete_outline, color: C.red),
                title: const Text('Xoá tin', style: TextStyle(color: C.red)),
                onTap: () {
                  Navigator.pop(ctx);
                  _act('delete', m);
                },
              ),
          ]),
        ),
      ),
    );
  }

  Future<File?> _image(String fileId) => _img[fileId] ??= () async {
        final dir = Directory('${(await getApplicationSupportDirectory()).path}/teamchat_img');
        if (!await dir.exists()) await dir.create(recursive: true);
        final f = File('${dir.path}/$fileId.jpg');
        if (await f.exists()) return f;
        try {
          final j = await _api!.call('file', {'fileId': fileId});
          await f.writeAsBytes(base64Decode('${j['b64']}'));
          return f;
        } catch (_) {
          return null;
        }
      }();

  // ---------- thành viên (chủ) ----------
  Future<void> _members() async {
    try {
      final j = await _api!.call('members');
      final list = [for (final m in (j['members'] as List? ?? [])) Map<String, dynamic>.from(m)];
      if (!mounted) return;
      await showModalBottomSheet(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        builder: (ctx) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Text('Thành viên', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              for (final m in list)
                ListTile(
                  dense: true,
                  leading: Icon(m['role'] == 'owner' ? Icons.star : Icons.person, color: m['active'] == true ? C.green : C.muted),
                  title: Text('${m['name']}${m['role'] == 'owner' ? ' (chủ)' : ''}'),
                  subtitle: Text([
                    if (m['active'] != true) 'đã khoá',
                    if ((m['lastSeen'] ?? 0) > 0) 'online ${fmtAgo((m['lastSeen'] as num).toInt())}',
                    if ('${m['code']}'.isNotEmpty) 'mã: ${m['code']}',
                  ].join(' · ')),
                  trailing: s.chatRole == 'owner' && m['role'] != 'owner'
                      ? Switch(
                          value: m['active'] == true,
                          onChanged: (v) async {
                            Navigator.pop(ctx);
                            await _api!.call('setActive', {'name': m['name'], 'active': v});
                            _members();
                          },
                        )
                      : null,
                ),
              if (s.chatRole == 'owner') ...[
                const SizedBox(height: 8),
                FilledButton.icon(
                  onPressed: () async {
                    Navigator.pop(ctx);
                    await _addMember();
                  },
                  icon: const Icon(Icons.person_add),
                  label: const Text('Thêm thành viên (tạo mã mời)'),
                ),
                const SizedBox(height: 6),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(minimumSize: const Size(44, 46)),
                  onPressed: () async {
                    Navigator.pop(ctx);
                    await _addRoom();
                  },
                  icon: const Icon(Icons.forum_outlined),
                  label: const Text('Tạo phòng mới'),
                ),
              ],
            ]),
          ),
        ),
      );
    } catch (e) {
      if (mounted) toast(context, '$e');
    }
  }

  Future<String?> _ask(String title, String hint) async {
    final c = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(controller: c, autofocus: true, decoration: InputDecoration(hintText: hint)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Huỷ')),
          FilledButton(onPressed: () => Navigator.pop(ctx, c.text.trim()), child: const Text('OK')),
        ],
      ),
    );
  }

  Future<void> _addMember() async {
    final name = await _ask('Tên thành viên', 'vd: Anh Long, 小王');
    if (name == null || name.isEmpty) return;
    try {
      final j = await _api!.call('addMember', {'name': name});
      final msg = 'Mời $name vào chat Học Trung Anh:\n1) Cài app, vào Trang chủ → Chat với mọi người\n2) Link máy chủ: ${s.chatUrl}\n3) Mã của bạn: ${j['code']}';
      await Share.share(msg);
    } catch (e) {
      if (mounted) toast(context, '$e');
    }
  }

  Future<void> _addRoom() async {
    final name = await _ask('Tên phòng', 'vd: Nhóm QA, Lớp tiếng Trung');
    if (name == null || name.isEmpty) return;
    try {
      await _api!.call('addRoom', {'name': name});
      await _connect(silent: true);
    } catch (e) {
      if (mounted) toast(context, '$e');
    }
  }

  // ---------- giao diện ----------
  @override
  Widget build(BuildContext context) {
    return Scaffold(body: SafeArea(child: _connected || _msgs.isNotEmpty ? _chat() : _setup()));
  }

  Widget _setup() => ListView(padding: const EdgeInsets.all(20), children: [
        const BackHeader('Chat với mọi người', sub: 'Lưu trên Google Drive của chủ nhóm', showBack: true),
        const SizedBox(height: 14),
        TextField(controller: _url, decoration: const InputDecoration(labelText: 'Link máy chủ (…/exec)')),
        const SizedBox(height: 10),
        TextField(controller: _code, decoration: const InputDecoration(labelText: 'Mã của bạn (chủ nhóm cấp)')),
        if (_err != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_err!, style: const TextStyle(color: C.red, fontSize: 13))),
        const SizedBox(height: 14),
        FilledButton(
          onPressed: _connecting ? null : _connect,
          child: _connecting
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : const Text('Vào chat'),
        ),
        const SizedBox(height: 20),
        const Text('Bạn là chủ nhóm? Cài máy chủ 1 lần (miễn phí, lưu trên Drive của bạn):', style: TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        const Text(
          '1. Mở Google Sheet mới → Tiện ích mở rộng → Apps Script.\n'
          '2. Dán mã máy chủ (nút dưới) → Lưu → chọn hàm setup → Chạy → cấp quyền.\n'
          '3. Xem tab Members trong Sheet: dòng đầu là bạn (chủ) và mã của bạn.\n'
          '4. Triển khai → Triển khai mới → Ứng dụng web → Thực thi: Tôi → Truy cập: Bất kỳ ai → sao chép link …/exec.\n'
          '5. Dán link + mã vào đây → Vào chat. Thêm người bằng nút 👥 → gửi mã mời qua Zalo.',
          style: TextStyle(fontSize: 13, height: 1.6),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(minimumSize: const Size(44, 48)),
          onPressed: () => launchUrl(Uri.parse(_scriptUrl), mode: LaunchMode.externalApplication),
          icon: const Icon(Icons.code),
          label: const Text('Mở mã máy chủ (Code.gs)'),
        ),
      ]);

  Widget _chat() {
    final all = _sorted;
    final pins = all.where((m) => m['pinned'] == true && m['deleted'] != true).toList();
    final roomName = '${_rooms.where((r) => r['id'] == _room).firstOrNull?['name'] ?? 'Phòng chung'}';
    return Column(children: [
      Container(
        color: Colors.white,
        padding: const EdgeInsets.fromLTRB(4, 6, 4, 6),
        child: Row(children: [
          IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.chevron_left)),
          Expanded(
            child: PopupMenuButton<String>(
              tooltip: 'Đổi phòng',
              onSelected: (v) {
                setState(() => _room = v);
                _loadCache();
                _fetch();
              },
              itemBuilder: (_) => [for (final r in _rooms) PopupMenuItem(value: '${r['id']}', child: Text('${r['name']}'))],
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Flexible(child: Text(roomName, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
                  const Icon(Icons.arrow_drop_down, size: 20),
                ]),
                Text(_err != null ? 'Ngoại tuyến · xem tin đã lưu' : 'Bạn: ${s.chatName}${s.chatRole == 'owner' ? ' (chủ)' : ''}',
                    style: TextStyle(fontSize: 11, color: _err != null ? C.red : C.muted)),
              ]),
            ),
          ),
          IconButton(
            tooltip: s.chatShowVi ? 'Đang hiện bản dịch' : 'Đang ẩn bản dịch',
            onPressed: () {
              setState(() => s.chatShowVi = !s.chatShowVi);
              s.saveSettings(notify: false);
            },
            icon: Icon(Icons.translate, color: s.chatShowVi ? C.red : C.muted),
          ),
          IconButton(tooltip: 'Gọi video', onPressed: _connected ? _call : null, icon: const Icon(Icons.videocam_outlined)),
          IconButton(tooltip: 'Thành viên', onPressed: _connected ? _members : null, icon: const Icon(Icons.group_outlined)),
          PopupMenuButton<String>(
            onSelected: (v) {
              if (v == 'out') {
                _poll?.cancel();
                s.chatCode = '';
                s.saveSettings(notify: false);
                setState(() {
                  _api = null;
                  _msgs.clear();
                });
              }
            },
            itemBuilder: (_) => const [PopupMenuItem(value: 'out', child: Text('Đăng xuất chat'))],
          ),
        ]),
      ),
      if (pins.isNotEmpty)
        Material(
          color: C.amberBg,
          child: InkWell(
            onTap: () => setState(() => _pinsOpen = !_pinsOpen),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  const Icon(Icons.push_pin, size: 16, color: C.amber),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(_pinsOpen ? '${pins.length} tin đã ghim' : '${pins.last['text']}',
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                  ),
                  Icon(_pinsOpen ? Icons.expand_less : Icons.expand_more, size: 18),
                ]),
                if (_pinsOpen)
                  for (final p in pins)
                    Padding(
                      padding: const EdgeInsets.only(top: 4, left: 22),
                      child: Text('${p['name']}: ${p['text']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12)),
                    ),
              ]),
            ),
          ),
        ),
      Expanded(
        child: all.isEmpty
            ? const Center(child: Text('Chưa có tin nào. Chào mọi người bằng tiếng Trung nhé! 你好！', style: TextStyle(color: C.muted)))
            : ListView.builder(
                controller: _scroll,
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                itemCount: all.length,
                itemBuilder: (_, i) => _bubble(all[i]),
              ),
      ),
      const SttIndicator(),
      if (_reply != null)
        Container(
          color: C.blueBg,
          padding: const EdgeInsets.fromLTRB(14, 6, 4, 6),
          child: Row(children: [
            const Icon(Icons.reply, size: 16, color: C.blue),
            const SizedBox(width: 6),
            Expanded(child: Text('Trả lời ${_reply!['name']}: ${_reply!['text']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12))),
            IconButton(onPressed: () => setState(() => _reply = null), icon: const Icon(Icons.close, size: 18)),
          ]),
        ),
      Container(
        color: Colors.white,
        padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            IconButton(tooltip: 'Gửi ảnh', onPressed: _connected && !_busy ? _sendPhoto : null, icon: const Icon(Icons.image_outlined)),
            Expanded(
              child: TextField(
                controller: _input,
                minLines: 1,
                maxLines: 4,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(hintText: 'Nhắn tiếng Trung (có pinyin tự động)…', isDense: true),
              ),
            ),
            IconButton(
              tooltip: 'Nói',
              onPressed: _toggleMic,
              icon: SIcon(Ico.mic, color: _mic ? C.red : C.green),
            ),
            IconButton.filled(
              onPressed: _connected && !_busy ? () => _send() : null,
              icon: _busy
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const SIcon(Ico.send, color: Colors.white, size: 18),
            ),
          ]),
          if (_hanRe.hasMatch(_input.text))
            Align(alignment: Alignment.centerLeft, child: Padding(padding: const EdgeInsets.only(left: 48), child: PinyinText(s.autoPinyin(_input.text), size: 12))),
          Row(children: [
            const SizedBox(width: 40),
            Checkbox(
              value: s.chatSendVi,
              visualDensity: VisualDensity.compact,
              onChanged: (v) {
                setState(() => s.chatSendVi = v == true);
                s.saveSettings(notify: false);
              },
            ),
            const Expanded(child: Text('Gửi kèm bản dịch (AI)', style: TextStyle(fontSize: 12, color: C.muted))),
          ]),
        ]),
      ),
    ]);
  }

  Widget _bubble(Map<String, dynamic> m) {
    final me = _mine(m);
    final deleted = m['deleted'] == true;
    final text = '${m['text'] ?? ''}';
    final py = '${m['pinyin'] ?? ''}'.isNotEmpty ? '${m['pinyin']}' : (_hanRe.hasMatch(text) ? s.autoPinyin(text) : '');
    final vi = _viCache['${m['id']}'] ?? '${m['vi'] ?? ''}';
    final reactions = Map<String, dynamic>.from(m['reactions'] as Map? ?? {});
    final reply = '${m['replyTo'] ?? ''}'.isNotEmpty ? _msgs['${m['replyTo']}'] : null;
    final ts = DateTime.fromMillisecondsSinceEpoch((m['ts'] as num).toInt());
    Widget content;
    if (deleted) {
      content = const Text('Tin đã bị xoá', style: TextStyle(fontStyle: FontStyle.italic, color: C.muted));
    } else if (m['type'] == 'call') {
      content = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('📹 Cuộc gọi video', style: TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        FilledButton.icon(
          onPressed: () => launchUrl(Uri.parse(text), mode: LaunchMode.externalApplication),
          icon: const Icon(Icons.videocam, size: 18),
          label: const Text('Tham gia'),
        ),
      ]);
    } else {
      content = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (m['type'] == 'image' && '${m['fileId']}'.isNotEmpty)
          FutureBuilder<File?>(
            future: _image('${m['fileId']}'),
            builder: (_, snap) => snap.data == null
                ? const SizedBox(width: 160, height: 120, child: Center(child: CircularProgressIndicator(strokeWidth: 2)))
                : ClipRRect(borderRadius: BorderRadius.circular(10), child: Image.file(snap.data!, width: 220, fit: BoxFit.cover)),
          ),
        if (text.isNotEmpty && s.showPinyin && py.isNotEmpty) PinyinText(py, size: 12),
        if (text.isNotEmpty) Text(text, style: const TextStyle(fontSize: 17, height: 1.4)),
        if (s.chatShowVi && vi.isNotEmpty) Text(vi, style: const TextStyle(fontSize: 12, color: C.muted)),
      ]);
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(mainAxisAlignment: me ? MainAxisAlignment.end : MainAxisAlignment.start, crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (!me) ...[AiAvatar('user:${m['name']}', label: '${m['name']}', color: C.blue, size: 30), const SizedBox(width: 6)],
        Flexible(
          child: GestureDetector(
            onLongPress: deleted || !_connected ? null : () => _menu(m),
            onTap: () {
              if (text.isNotEmpty && m['type'] == 'text') Speaker.say(text, lang: _hanRe.hasMatch(text) ? 'zh' : 'en');
            },
            child: Column(crossAxisAlignment: me ? CrossAxisAlignment.end : CrossAxisAlignment.start, children: [
              if (!me) Text('${m['name']}', style: const TextStyle(fontSize: 11, color: C.muted)),
              Container(
                constraints: const BoxConstraints(maxWidth: 290),
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                decoration: BoxDecoration(
                  color: me ? C.redBg : Colors.white,
                  border: Border.all(color: m['pinned'] == true ? C.amber : C.line),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  if (reply != null)
                    Container(
                      margin: const EdgeInsets.only(bottom: 4),
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(color: const Color(0x11000000), borderRadius: BorderRadius.circular(8)),
                      child: Text('${reply['name']}: ${reply['text']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11)),
                    ),
                  content,
                ]),
              ),
              Row(mainAxisSize: MainAxisSize.min, children: [
                if (m['pinned'] == true) const Icon(Icons.push_pin, size: 12, color: C.amber),
                for (final e in reactions.entries)
                  if ((e.value as List).isNotEmpty)
                    GestureDetector(
                      onTap: _connected ? () => _act('react', m, {'emoji': e.key}) : null,
                      child: Container(
                        margin: const EdgeInsets.only(left: 4, top: 2),
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                        decoration: BoxDecoration(color: Colors.white, border: Border.all(color: C.line), borderRadius: BorderRadius.circular(99)),
                        child: Text('${e.key} ${(e.value as List).length}', style: const TextStyle(fontSize: 12)),
                      ),
                    ),
                const SizedBox(width: 4),
                Text('${ts.hour.toString().padLeft(2, '0')}:${ts.minute.toString().padLeft(2, '0')}', style: const TextStyle(fontSize: 10, color: C.muted)),
              ]),
            ]),
          ),
        ),
      ]),
    );
  }
}
