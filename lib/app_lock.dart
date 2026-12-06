import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Khoá app bằng mật khẩu: băm SHA-256 nhiều vòng + muối, khoá tạm khi nhập sai nhiều lần,
/// tự khoá khi rời app (ngay lập tức hoặc sau 1 / 5 phút).
class AppLockStore {
  AppLockStore._();
  static late SharedPreferences _p;
  static Future<void> init() async {
    _p = await SharedPreferences.getInstance();
    await applySecure();
  }

  // ----- vân tay / khuôn mặt -----
  static final _auth = LocalAuthentication();
  static bool get bio => _p.getBool('lockBio') ?? false;
  static set bio(bool v) => _p.setBool('lockBio', v);

  static Future<bool> bioAvailable() async {
    try {
      return await _auth.isDeviceSupported() && await _auth.canCheckBiometrics && (await _auth.getAvailableBiometrics()).isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> bioUnlock() async {
    try {
      return await _auth.authenticate(
        localizedReason: 'Mở khoá Học Trung Anh',
        options: const AuthenticationOptions(biometricOnly: true, stickyAuth: true),
      );
    } catch (_) {
      return false;
    }
  }

  // ----- che nội dung trong đa nhiệm + chặn chụp màn hình khi đã đặt khoá -----
  static const _ch = MethodChannel('hta/secure');
  static bool get secure => _p.getBool('lockSecure') ?? true;
  static set secure(bool v) {
    _p.setBool('lockSecure', v);
    applySecure();
  }

  static Future<void> applySecure() async {
    try {
      await _ch.invokeMethod('set', enabled && secure);
    } catch (_) {}
  }

  static bool get enabled => (_p.getString('lockHash') ?? '').isNotEmpty;
  static int get delaySec => _p.getInt('lockDelay') ?? 0; // 0 = khoá ngay khi rời app
  static set delaySec(int v) => _p.setInt('lockDelay', v);

  static String _hash(String pw, String salt) {
    List<int> h = utf8.encode('$salt|$pw');
    for (var i = 0; i < 20000; i++) {
      h = sha256.convert([...h, ...utf8.encode(salt)]).bytes;
    }
    return base64Encode(h);
  }

  static Future<void> setPassword(String pw) async {
    final r = Random.secure();
    final salt = base64Encode(List.generate(16, (_) => r.nextInt(256)));
    await _p.setString('lockSalt', salt);
    await _p.setString('lockHash', _hash(pw, salt));
    await _p.remove('lockFails');
    await _p.remove('lockUntil');
    await applySecure();
  }

  static Future<void> remove() async {
    await _p.remove('lockBio');
    await _p.remove('lockHash');
    await _p.remove('lockSalt');
    await _p.remove('lockFails');
    await _p.remove('lockUntil');
    await applySecure();
  }

  /// Còn bị khoá tạm (do nhập sai nhiều lần) bao lâu.
  static Duration get wait {
    final until = _p.getInt('lockUntil') ?? 0;
    final d = DateTime.fromMillisecondsSinceEpoch(until).difference(DateTime.now());
    return d.isNegative ? Duration.zero : d;
  }

  static int get fails => _p.getInt('lockFails') ?? 0;

  /// Kiểm tra mật khẩu; sai 5 lần → khoá 30 giây, mỗi lần sai tiếp theo gấp đôi (tối đa 1 giờ).
  static Future<bool> check(String pw) async {
    if (wait > Duration.zero) return false;
    final ok = _hash(pw, _p.getString('lockSalt') ?? '') == _p.getString('lockHash');
    if (ok) {
      await _p.remove('lockFails');
      await _p.remove('lockUntil');
      return true;
    }
    final f = fails + 1;
    await _p.setInt('lockFails', f);
    if (f >= 5) {
      final sec = min(3600, 30 * pow(2, f - 5).toInt());
      await _p.setInt('lockUntil', DateTime.now().add(Duration(seconds: sec)).millisecondsSinceEpoch);
    }
    return false;
  }
}

/// Bọc toàn bộ app: hiện màn khoá khi mở app và khi quay lại sau thời gian đã đặt.
class AppLock extends StatefulWidget {
  final Widget child;
  const AppLock({super.key, required this.child});
  @override
  State<AppLock> createState() => _AppLockState();
}

class _AppLockState extends State<AppLock> with WidgetsBindingObserver {
  bool _locked = AppLockStore.enabled;
  DateTime? _left;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!AppLockStore.enabled) return;
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      _left ??= DateTime.now();
      if (AppLockStore.delaySec == 0) setState(() => _locked = true); // che nội dung ngay
    }
    if (state == AppLifecycleState.resumed && _left != null) {
      if (DateTime.now().difference(_left!).inSeconds >= AppLockStore.delaySec) setState(() => _locked = true);
      _left = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Stack(children: [
      widget.child,
      if (_locked && AppLockStore.enabled) Positioned.fill(child: LockScreen(onUnlock: () => setState(() => _locked = false))),
    ]);
  }
}

class LockScreen extends StatefulWidget {
  final VoidCallback onUnlock;
  const LockScreen({super.key, required this.onUnlock});
  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  final _c = TextEditingController();
  String? _err;
  bool _busy = false, _hide = true;

  @override
  void initState() {
    super.initState();
    if (AppLockStore.bio) WidgetsBinding.instance.addPostFrameCallback((_) => _finger());
  }

  Future<void> _finger() async {
    if (AppLockStore.wait > Duration.zero) return;
    final ok = await AppLockStore.bioUnlock();
    if (ok && mounted) widget.onUnlock();
  }

  Future<void> _go() async {
    if (_busy) return;
    final w = AppLockStore.wait;
    if (w > Duration.zero) {
      setState(() => _err = 'Nhập sai nhiều lần. Thử lại sau ${w.inMinutes > 0 ? '${w.inMinutes} phút ' : ''}${w.inSeconds % 60} giây.');
      return;
    }
    setState(() => _busy = true);
    final ok = await AppLockStore.check(_c.text);
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) {
      _c.clear();
      _err = null;
      widget.onUnlock();
    } else {
      final w2 = AppLockStore.wait;
      setState(() => _err = w2 > Duration.zero
          ? 'Sai mật khẩu. App bị khoá ${w2.inSeconds} giây.'
          : 'Sai mật khẩu (${AppLockStore.fails}/5 lần trước khi bị khoá tạm).');
      _c.clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFF1B1B20),
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.lock_outline, color: Colors.white, size: 56),
              const SizedBox(height: 12),
              const Text('Học Trung Anh đã khoá', style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w700)),
              const SizedBox(height: 20),
              TextField(
                controller: _c,
                autofocus: true,
                obscureText: _hide,
                style: const TextStyle(color: Colors.white, fontSize: 20, letterSpacing: 2),
                onSubmitted: (_) => _go(),
                decoration: InputDecoration(
                  hintText: 'Mật khẩu',
                  hintStyle: const TextStyle(color: Colors.white54),
                  filled: true,
                  fillColor: const Color(0xFF2C2C33),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                  suffixIcon: IconButton(
                    onPressed: () => setState(() => _hide = !_hide),
                    icon: Icon(_hide ? Icons.visibility : Icons.visibility_off, color: Colors.white54),
                  ),
                ),
              ),
              if (_err != null) ...[
                const SizedBox(height: 10),
                Text(_err!, textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFFF2A39C))),
              ],
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  style: FilledButton.styleFrom(minimumSize: const Size(44, 52)),
                  onPressed: _busy ? null : _go,
                  child: _busy
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Text('Mở khoá'),
                ),
              ),
              if (AppLockStore.bio) ...[
                const SizedBox(height: 10),
                TextButton.icon(
                  onPressed: _finger,
                  icon: const Icon(Icons.fingerprint, color: Colors.white, size: 30),
                  label: const Text('Mở bằng vân tay', style: TextStyle(color: Colors.white)),
                ),
              ],
              const SizedBox(height: 14),
              const Text('Quên mật khẩu: phải xoá dữ liệu app (Cài đặt Android → Ứng dụng → Học Trung Anh → Xoá dữ liệu). Nên sao lưu trước.',
                  textAlign: TextAlign.center, style: TextStyle(color: Colors.white38, fontSize: 12)),
            ]),
          ),
        ),
      ),
    );
  }
}
