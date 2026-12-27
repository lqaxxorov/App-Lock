import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

// Dastur shu funksiyadan ishga tushadi
void main() {
  runApp(const AppLockUz());
}

// Ilovaning umumiy mavzusi va boshlang'ich sahifasi
class AppLockUz extends StatelessWidget {
  const AppLockUz({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Ilova Qulfi',
      debugShowCheckedModeBanner: false,
      // Dark (qorong'i) mavzu sozlamalari
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: const Color(0xFF121212),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFF00C853),
          secondary: Color(0xFF1E1E1E),
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF1E1E1E),
          elevation: 0,
        ),
      ),
      home: const LockScreen(),
    );
  }
}

// ==========================================
// 1. QULF EKRANI (PIN / Parol / Barmoq izi)
// ==========================================
class LockScreen extends StatefulWidget {
  const LockScreen({super.key});

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  // Parolni xavfsiz saqlash obyekti
  final FlutterSecureStorage _secureStorage = const FlutterSecureStorage();
  // Biometrika (barmoq izi) obyekti
  final LocalAuthentication _localAuth = LocalAuthentication();
  // Kiritilgan matnni o'qish uchun kontroller
  final TextEditingController _inputController = TextEditingController();

  String? _savedSecret;
  bool _isPinMode = true; // true = cheksiz PIN raqam, false = harf/raqam parol
  bool _isLoading = true;
  String _errorMessage = '';

  @override
  void initState() {
    super.initState();
    _loadSecret();
  }

  // Saqlangan kodni o'qish
  Future<void> _loadSecret() async {
    final secret = await _secureStorage.read(key: 'user_secret');
    final mode = await _secureStorage.read(key: 'lock_mode');
    setState(() {
      _savedSecret = secret;
      _isPinMode = (mode ?? 'pin') == 'pin';
      _isLoading = false;
    });

    // Kod avval o'rnatilgan bo'lsa, barmoq izini so'rash
    if (_savedSecret != null) {
      _authenticateWithBiometrics();
    }
  }

  // Barmoq izi orqali ochish funksiyasi
  Future<void> _authenticateWithBiometrics() async {
    try {
      final bool canCheck = await _localAuth.canCheckBiometrics;
      final bool isSupported = await _localAuth.isDeviceSupported();

      if (canCheck && isSupported) {
        final bool authenticated = await _localAuth.authenticate(
          localizedReason: 'Ilovani ochish uchun barmoq izingizni bosing',
          options: const AuthenticationOptions(
            biometricOnly: true,
            stickyAuth: true,
          ),
        );

        if (authenticated && mounted) {
          _openHomeScreen();
        }
      }
    } on PlatformException catch (_) {
      // Qurilmada barmoq izi bo'lmasa yoki bekor qilinsa, xato chiqarmaymiz
    }
  }

  // Yangi kodni saqlash yoki eski kodni tekshirish
  Future<void> _handleSubmit() async {
    final entered = _inputController.text.trim();

    if (entered.isEmpty) {
      setState(() => _errorMessage = 'Iltimos, kodni kiriting!');
      return;
    }

    if (_savedSecret == null) {
      // Cheksiz uzunlikdagi yangi PIN yoki parolni saqlash
      await _secureStorage.write(key: 'user_secret', value: entered);
      await _secureStorage.write(
        key: 'lock_mode',
        value: _isPinMode ? 'pin' : 'password',
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Qulf kodi muvaffaqiyatli saqlandi!')),
        );
        _openHomeScreen();
      }
    } else {
      // Kiritilgan kodni tekshirish
      if (entered == _savedSecret) {
        _openHomeScreen();
      } else {
        setState(() {
          _errorMessage = 'Kod noto‘g‘ri! Qayta urinib ko‘ring.';
          _inputController.clear();
        });
      }
    }
  }

  // Ilovalar ro'yxati ekraniga o'tish
  void _openHomeScreen() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const AppsListScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final isFirstTime = _savedSecret == null;

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.lock_outline, size: 72, color: Color(0xFF00C853)),
              const SizedBox(height: 16),
              Text(
                isFirstTime ? 'Yangi qulf o‘rnating' : 'Ilova qulflangan',
                style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Text(
                isFirstTime
                    ? 'Istalgan uzunlikdagi PIN-kod yoki parol kiriting'
                    : 'Kirish uchun parolingizni yoki barmoq izini kiriting',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.grey),
              ),
              const SizedBox(height: 24),

              // PIN yoki Parol turini tanlash
              if (isFirstTime)
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(value: true, label: Text('PIN (Raqam)')),
                    ButtonSegment(value: false, label: Text('Parol (Matn)')),
                  ],
                  selected: {_isPinMode},
                  onSelectionChanged: (val) {
                    setState(() {
                      _isPinMode = val.first;
                      _inputController.clear();
                      _errorMessage = '';
                    });
                  },
                ),
              const SizedBox(height: 20),

              // Cheksiz uzunlikdagi kiritish maydoni
              TextField(
                controller: _inputController,
                obscureText: true,
                keyboardType: _isPinMode ? TextInputType.number : TextInputType.text,
                inputFormatters: _isPinMode
                    ? [FilteringTextInputFormatter.digitsOnly]
                    : null,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 22, letterSpacing: 4),
                decoration: InputDecoration(
                  hintText: _isPinMode ? 'Masalan: 123456789' : 'Parolni kiriting',
                  filled: true,
                  fillColor: const Color(0xFF1E1E1E),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
                onSubmitted: (_) => _handleSubmit(),
              ),

              if (_errorMessage.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(_errorMessage, style: const TextStyle(color: Colors.redAccent)),
              ],
              const SizedBox(height: 20),

              // Tasdiqlash tugmasi
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: _handleSubmit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF00C853),
                    foregroundColor: Colors.black,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text(
                    isFirstTime ? 'Saqlash va kirish' : 'Ochish',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ),
              ),

              // Barmoq izi tugmasi
              if (!isFirstTime) ...[
                const SizedBox(height: 16),
                TextButton.icon(
                  onPressed: _authenticateWithBiometrics,
                  icon: const Icon(Icons.fingerprint, size: 28),
                  label: const Text('Barmoq izi bilan ochish'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// ==========================================
// 2. ILOVALAR RO'YXATI (Tanlash va saqlash)
// ==========================================
class AppsListScreen extends StatefulWidget {
  const AppsListScreen({super.key});

  @override
  State<AppsListScreen> createState() => _AppsListScreenState();
}

class _AppsListScreenState extends State<AppsListScreen> {
  // Qulflash uchun tanlanadigan ilovalar ro'yxati
  final List> _apps = [
    {'id': 'org.telegram.messenger', 'name': 'Telegram'},
    {'id': 'com.instagram.android', 'name': 'Instagram'},
    {'id': 'com.whatsapp', 'name': 'WhatsApp'},
    {'id': 'com.google.android.youtube', 'name': 'YouTube'},
    {'id': 'com.android.gallery3d', 'name': 'Galereya'},
    {'id': 'com.android.settings', 'name': 'Sozlamalar'},
  ];

  Set<String> _lockedApps = {};

  @override
  void initState() {
    super.initState();
    _loadLockedApps();
  }

  // Saqlangan ilovalar ro'yxatini yuklash
  Future<void> _loadLockedApps() async {
    final prefs = await SharedPreferences.getInstance();
    final savedList = prefs.getStringList('locked_apps') ?? [];
    setState(() {
      _lockedApps = savedList.toSet();
    });
  }

  // Ilovani qulflash yoki ochish holatini saqlash
  Future<void> _toggleAppLock(String appId, bool shouldLock) async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      if (shouldLock) {
        _lockedApps.add(appId);
      } else {
        _lockedApps.remove(appId);
      }
    });
    await prefs.setStringList('locked_apps', _lockedApps.toList());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Qulflanadigan ilovalar'),
        actions: [
          IconButton(
            tooltip: 'Qulfga qaytish',
            icon: const Icon(Icons.lock),
            onPressed: () {
              Navigator.of(context).pushReplacement(
                MaterialPageRoute(builder: (_) => const LockScreen()),
              );
            },
          ),
        ],
      ),
      body: ListView.separated(
        padding: const EdgeInsets.all(12),
        itemCount: _apps.length,
        separatorBuilder: (_, __) => const Divider(color: Colors.white10),
        itemBuilder: (context, index) {
          final app = _apps[index];
          final appId = app['id']!;
          final isLocked = _lockedApps.contains(appId);

          return SwitchListTile(
            secondary: CircleAvatar(
              backgroundColor: isLocked ? const Color(0xFF00C853) : Colors.grey[800],
              child: Icon(
                isLocked ? Icons.lock : Icons.lock_open,
                color: isLocked ? Colors.black : Colors.white,
              ),
            ),
            title: Text(app['name']!, style: const TextStyle(fontSize: 16)),
            subtitle: Text(
              isLocked ? 'Himoyalangan' : 'Ochiq',
              style: TextStyle(color: isLocked ? const Color(0xFF00C853) : Colors.grey),
            ),
            value: isLocked,
            activeColor: const Color(0xFF00C853),
            onChanged: (val) => _toggleAppLock(appId, val),
          );
        },
      ),
    );
  }
}
