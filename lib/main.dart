import 'kit.dart';
import 'member.dart';
import 'ork.dart';
import 'community.dart';
import 'atlas.dart';
import 'phone.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'data.dart';
import 'design.dart';
import 'chat.dart';
import 'admin.dart';
import 'dashboard.dart';
import 'profile.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: ink,
    ),
  );
  try {
    await Firebase.initializeApp();
    runApp(const DamarApp());
  } catch (e) {
    runApp(
      MaterialApp(
        theme: design(const Color(0xffe65d65)),
        home: Scaffold(
          body: Blank(
            icon: Icons.error_outline,
            title: 'تعذر تهيئة Firebase',
            detail: 'راجع إعدادات Android في GitHub. $e',
          ),
        ),
      ),
    );
  }
}

class DamarApp extends StatefulWidget {
  const DamarApp({super.key});
  @override
  State<DamarApp> createState() => _DamarAppState();
}

class _DamarAppState extends State<DamarApp> {
  final config = LiveConfig();
  final store = Store();
  late final authStream = store.auth.authStateChanges();
  @override
  void initState() {
    super.initState();
    unawaited(config.start());
  }

  @override
  void dispose() {
    config.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext c) => ListenableBuilder(
    listenable: config,
    builder: (c, _) {
      final color = brandAccent(config.accent);
      return MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'DAMAR Control',
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: design(color),
        home: StreamBuilder<User?>(
          stream: authStream,
          builder: (c, s) {
            if (s.hasError) {
              return Scaffold(
                body: Blank(
                  icon: Icons.error_outline,
                  title: 'خطأ المصادقة',
                  detail: explain(s.error!),
                ),
              );
            }
            if (s.connectionState == ConnectionState.waiting) {
              return const StartView('استعادة جلسة الدخول');
            }
            final user = s.data;
            return user == null
                ? Login(store: store)
                : Identity(
                  key: ValueKey(user.uid),
                  store: store,
                  user: user,
                  config: config,
                );
          },
        ),
      );
    },
  );
}

class Login extends StatefulWidget {
  final Store store;
  const Login({super.key, required this.store});
  @override
  State<Login> createState() => _LoginState();
}

class _LoginState extends State<Login> {
  final mail = TextEditingController(), pass = TextEditingController();
  bool signup = false, busy = false, hidden = true;
  String error = '';
  @override
  void dispose() {
    mail.dispose();
    pass.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (busy) return;
    if (mail.text.trim().isEmpty || pass.text.length < 6) {
      setState(() => error = 'أدخل البريد وكلمة مرور من 6 أحرف على الأقل');
      return;
    }
    setState(() {
      busy = true;
      error = '';
    });
    try {
      if (signup) {
        await widget.store.auth.createUserWithEmailAndPassword(
          email: mail.text.trim(),
          password: pass.text,
        );
      } else {
        await widget.store.auth.signInWithEmailAndPassword(
          email: mail.text.trim(),
          password: pass.text,
        );
      }
    } catch (e) {
      if (mounted) setState(() => error = explain(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext c) => Scaffold(
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(26),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Mark(size: 70),
                ),
                const SizedBox(height: 24),
                Text(
                  'DAMAR / CONTROL',
                  style: TextStyle(
                    color: accent(c),
                    fontSize: 13,
                    letterSpacing: 2,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 9),
                Text(
                  signup ? 'انضم إلى المجتمع' : 'أهلاً بعودتك',
                  style: const TextStyle(
                    fontSize: 34,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const Text(
                  'مساحتك للدردشة وإدارة عالمك.',
                  style: TextStyle(color: muted),
                ),
                const SizedBox(height: 32),
                TextField(
                  controller: mail,
                  keyboardType: TextInputType.emailAddress,
                  textDirection: TextDirection.ltr,
                  autofillHints: const [AutofillHints.email],
                  decoration: const InputDecoration(
                    labelText: 'البريد الإلكتروني',
                    prefixIcon: Icon(Icons.alternate_email_rounded),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: pass,
                  obscureText: hidden,
                  textDirection: TextDirection.ltr,
                  autofillHints: const [AutofillHints.password],
                  decoration: InputDecoration(
                    labelText: 'كلمة المرور',
                    prefixIcon: const Icon(Icons.lock_outline),
                    suffixIcon: IconButton(
                      onPressed: () => setState(() => hidden = !hidden),
                      icon: Icon(
                        hidden
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                      ),
                    ),
                  ),
                ),
                if (error.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text(error, style: const TextStyle(color: crimson)),
                  ),
                const SizedBox(height: 22),
                FilledButton(
                  onPressed: busy ? null : submit,
                  child:
                      busy
                          ? const SizedBox.square(
                            dimension: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                          : Text(signup ? 'إنشاء حساب' : 'تسجيل الدخول'),
                ),
                TextButton(
                  onPressed:
                      busy
                          ? null
                          : () => setState(() {
                            signup = !signup;
                            error = '';
                          }),
                  child: Text(
                    signup ? 'لدي حساب بالفعل' : 'ليس لديك حساب؟ انضم الآن',
                  ),
                ),
                TextButton(
                  onPressed:
                      busy
                          ? null
                          : () async {
                            if (mail.text.trim().isEmpty) {
                              toast(c, 'أدخل بريدك أولاً');
                              return;
                            }
                            try {
                              await widget.store.auth.sendPasswordResetEmail(
                                email: mail.text.trim(),
                              );
                              if (c.mounted) {
                                toast(
                                  c,
                                  'إذا كان البريد مسجلاً ستصلك رسالة استعادة',
                                );
                              }
                            } catch (e) {
                              if (c.mounted) toast(c, explain(e));
                            }
                          },
                  child: const Text('نسيت كلمة المرور؟'),
                ),
                const SizedBox(height: 30),
                const Text(
                  'ANDROID  •  BETA  /  0.4.0-dev.2.3',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: muted,
                    fontSize: 10,
                    letterSpacing: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class Identity extends StatefulWidget {
  final Store store;
  final User user;
  final LiveConfig config;
  const Identity({
    super.key,
    required this.store,
    required this.user,
    required this.config,
  });
  @override
  State<Identity> createState() => _IdentityState();
}

class _IdentityState extends State<Identity> {
  late final Stream<DatabaseEvent> role, profile;
  @override
  void initState() {
    super.initState();
    role = widget.store.ref('roles/${widget.user.uid}').onValue;
    profile = widget.store.ref('profiles/${widget.user.uid}').onValue;
  }

  @override
  Widget build(BuildContext c) => StreamBuilder<DatabaseEvent>(
    stream: role,
    builder: (c, r) {
      if (r.hasError) {
        return Scaffold(
          body: Blank(
            icon: Icons.gpp_bad_outlined,
            title: 'تعذر قراءة الرتبة',
            detail: explain(r.error!),
            action: TextButton(
              onPressed: widget.store.auth.signOut,
              child: const Text('خروج'),
            ),
          ),
        );
      }
      if (!r.hasData) return const StartView('التحقق من صلاحياتك');
      final value = r.data!.snapshot.value;
      if (value == 'bridge') {
        return Scaffold(
          body: Blank(
            icon: Icons.lock_outline,
            title: 'حساب الجسر',
            detail: 'هذا الحساب ليس مخصصاً للتطبيق.',
            action: TextButton(
              onPressed: widget.store.auth.signOut,
              child: const Text('خروج'),
            ),
          ),
        );
      }
      return StreamBuilder<DatabaseEvent>(
        stream: profile,
        builder: (c, p) {
          if (p.hasError) {
            return Scaffold(
              body: Blank(
                icon: Icons.error_outline,
                title: 'تعذر قراءة الملف',
                detail: explain(p.error!),
                action: TextButton(
                  onPressed: widget.store.auth.signOut,
                  child: const Text('خروج'),
                ),
              ),
            );
          }
          if (!p.hasData) return const StartView('تحميل ملفك الشخصي');
          final name = obj(p.data!.snapshot.value)['name'];
          if (name == null) return ProfileSetup(store: widget.store);
          return Shell(
            store: widget.store,
            name: name.toString(),
            admin: value == 'admin',
            config: widget.config,
          );
        },
      );
    },
  );
}

class ProfileSetup extends StatefulWidget {
  final Store store;
  const ProfileSetup({super.key, required this.store});
  @override
  State<ProfileSetup> createState() => _ProfileSetupState();
}

class _ProfileSetupState extends State<ProfileSetup> {
  final name = TextEditingController();
  bool busy = false;
  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext c) => Scaffold(
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Mark(),
              const SizedBox(height: 18),
              const Heading(
                'هويتك في المجتمع',
                'اختر الاسم الذي يظهر بجانب رسائلك.',
              ),
              TextField(
                controller: name,
                maxLength: 40,
                decoration: const InputDecoration(labelText: 'اسم العرض'),
              ),
              FilledButton(
                onPressed:
                    busy
                        ? null
                        : () async {
                          final n = name.text.trim();
                          if (n.isEmpty) return;
                          setState(() => busy = true);
                          try {
                            await widget.store.profile(n);
                          } catch (e) {
                            if (c.mounted) toast(c, explain(e));
                          } finally {
                            if (mounted) setState(() => busy = false);
                          }
                        },
                child: Text(busy ? 'جاري الحفظ…' : 'متابعة'),
              ),
              TextButton(
                onPressed: widget.store.auth.signOut,
                child: const Text('تسجيل الخروج'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class Shell extends StatefulWidget {
  final Store store;
  final String name;
  final bool admin;
  final LiveConfig config;
  const Shell({
    super.key,
    required this.store,
    required this.name,
    required this.admin,
    required this.config,
  });
  @override
  State<Shell> createState() => _ShellState();
}

class StartView extends StatelessWidget {
  final String message;
  const StartView(this.message, {super.key});
  @override
  Widget build(BuildContext c) => Scaffold(
    body: SafeArea(
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Mark(size: 58),
            gap,
            const Text(
              'DAMAR CONTROL',
              style: TextStyle(
                fontSize: 16,
                letterSpacing: 2,
                fontWeight: FontWeight.w900,
              ),
            ),
            gap,
            const SizedBox(
              width: 140,
              child: LinearProgressIndicator(
                minHeight: 2,
                color: crimson,
                backgroundColor: line,
              ),
            ),
            gap,
            Text(message, style: soft),
          ],
        ),
      ),
    ),
  );
}

class _ShellState extends State<Shell> {
  static const tabs = ['الدردشة', 'النادي', 'السوق', 'حسابي'];
  static const icons = [
    Icons.forum_outlined,
    Icons.groups_2_outlined,
    Icons.storefront_outlined,
    Icons.person_outline,
  ];
  int current = 0;
  Store get s => widget.store;
  late final uid = s.uid;
  late final PhoneSync phone;
  final visited = {0};
  late final connection =
      FirebaseDatabase.instance.ref('.info/connected').onValue;
  @override
  void initState() {
    super.initState();
    phone = PhoneSync(s);
    unawaited(register());
  }

  Future<void> register() async {
    try {
      await s.ref('directory/$uid').set(widget.name);
      final date = s.ref('joined/$uid');
      if (!(await date.get()).exists && mounted) {
        await date.set(ServerValue.timestamp);
      }
    } catch (e) {
      if (mounted) {
        toast(context, 'تعذر تحديث دليل الأعضاء. راجع قواعد Firebase');
      }
    }
  }

  @override
  void didUpdateWidget(covariant Shell old) {
    super.didUpdateWidget(old);
    if (old.admin && !widget.admin) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.of(context).popUntil((route) => route.isFirst);
      });
    }
  }

  @override
  void dispose() {
    phone.dispose();
    super.dispose();
  }

  Widget page(int i) {
    if (widget.config.maintenance && !widget.admin && i != 3) {
      return const Blank(
        icon: Icons.construction,
        title: 'وضع الصيانة',
        detail: 'حاول مرة ثانية لاحقاً.',
      );
    }
    switch (i) {
      case 0:
        return ChatPage(
          store: s,
          name: widget.name,
          admin: widget.admin,
          enabled: widget.config.community,
        );
      case 1:
        return ClubPage(s);
      case 2:
        return MarketPage(s);
      default:
        return MemberView(s, uid, widget.name, config: widget.config);
    }
  }

  Widget drawer(BuildContext c) {
    Entry link(IconData icon, String title, Widget body) => Entry(
      icon,
      title,
      onTap: () {
        Navigator.pop(c);
        openPage(
          context,
          title,
          DataView(
            query: s.ref('roles/$uid'),
            render:
                (c, v) =>
                    v == 'admin'
                        ? body
                        : const Center(child: Text('الصلاحية غير متاحة')),
          ),
        );
      },
    );
    return Drawer(
      backgroundColor: ink,
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(13),
          children: [
            Padding(
              padding: const EdgeInsets.all(9),
              child: Row(
                children: [
                  MemberAvatar(store: s, uid: uid, name: widget.name, size: 52),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(widget.name, style: strong),
                        const Text(
                          'DAMAR   /   ADMIN',
                          style: TextStyle(
                            fontSize: 11,
                            color: crimson,
                            letterSpacing: 1.1,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 30),
            const Text('السيرفر', style: soft),
            gap,
            Panel([
              for (final (i, title, icon) in [
                (0, 'نظرة عامة', Icons.dashboard_outlined),
                (1, 'ملفات اللاعبين', Icons.sports_esports_outlined),
                (2, 'الأحداث', Icons.history),
                (3, 'رادار اللاعبين', Icons.radar),
                (4, 'الحماية', Icons.shield_outlined),
              ])
                link(icon, title, Dashboard(store: s, initialPage: i)),
              link(Icons.tune_rounded, 'مركز التحكم', ControlPage(store: s)),
              link(Icons.terminal, 'معاينة الأوامر', CommandBuilder(s)),
              link(
                Icons.add_location_outlined,
                'إدارة المعالم',
                Atlas(s, admin: true),
              ),
            ]),
            gap,
            const Text('التطبيق', style: soft),
            gap,
            Panel([
              link(
                Icons.manage_accounts_outlined,
                'الرتب والأعضاء',
                MembersPage(store: s),
              ),
              link(
                Icons.account_balance_outlined,
                'البنك والتصاريح',
                BankOffice(s),
              ),
              link(
                Icons.flag_outlined,
                'البلاغات',
                ListView(padding: inset, children: [Reports(store: s)]),
              ),
              link(
                Icons.workspace_premium_outlined,
                'منح الأوسمة',
                DirectoryPage(s, awards: true),
              ),
              for (final k in [
                'galleryReview',
                'gallery',
                'events',
                'polls',
                'suggestions',
              ])
                link(
                  {
                    'galleryReview': Icons.fact_check_outlined,
                    'gallery': Icons.image_outlined,
                    'events': Icons.emoji_events_outlined,
                    'polls': Icons.how_to_vote_outlined,
                    'suggestions': Icons.lightbulb_outline,
                  }[k]!,
                  labels[k]!,
                  Feed(s, k, admin: true),
                ),
            ]),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext c) => Scaffold(
    drawer: widget.admin ? Builder(builder: drawer) : null,
    drawerEdgeDragWidth: 34,
    body: SafeArea(
      bottom: false,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
            child: Row(
              children: [
                if (widget.admin)
                  Builder(
                    builder:
                        (d) => IconButton(
                          icon: const Icon(Icons.menu_rounded),
                          tooltip: 'الإدارة',
                          onPressed: Scaffold.of(d).openDrawer,
                        ),
                  )
                else
                  const Mark(size: 40),
                const SizedBox(width: 9),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'DAMAR CONTROL',
                        style: TextStyle(
                          fontSize: 11,
                          letterSpacing: 1.8,
                          fontWeight: FontWeight.w900,
                          color: crimson,
                        ),
                      ),
                      Text(
                        tabs[current],
                        style: Theme.of(c).textTheme.titleLarge,
                      ),
                    ],
                  ),
                ),
                StreamBuilder<DatabaseEvent>(
                  stream: connection,
                  builder: (c, snap) {
                    final ok = snap.data?.snapshot.value == true;
                    return Tooltip(
                      message: ok ? 'متصل بقاعدة البيانات' : 'الاتصال مقطوع',
                      child: Icon(
                        ok
                            ? Icons.cloud_done_outlined
                            : Icons.cloud_off_outlined,
                        color: ok ? white : muted,
                        size: 20,
                      ),
                    );
                  },
                ),
                const SizedBox(width: 13),
                GestureDetector(
                  onTap: () => select(3),
                  child: MemberAvatar(
                    store: s,
                    uid: uid,
                    name: widget.name,
                    size: 36,
                  ),
                ),
              ],
            ),
          ),
          if (widget.config.announcement.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
              child: Tile(
                padding: const EdgeInsets.all(10),
                child: Row(
                  children: [
                    Icon(Icons.campaign_outlined, color: accent(c)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        widget.config.announcement,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          Expanded(
            child: IndexedStack(
              index: current,
              children: [
                for (int i = 0; i < 4; i++)
                  TickerMode(
                    enabled: i == current,
                    child:
                        visited.contains(i) ? page(i) : const SizedBox.shrink(),
                  ),
              ],
            ),
          ),
        ],
      ),
    ),
    bottomNavigationBar: DecoratedBox(
      decoration: const BoxDecoration(
        color: panel,
        border: Border(top: BorderSide(color: line)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 7, 8, 7),
          child: Row(
            children: [
              for (final e in tabs.asMap().entries)
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => select(e.key),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 145),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      decoration: BoxDecoration(
                        color:
                            current == e.key
                                ? accent(c).withValues(alpha: .12)
                                : Colors.transparent,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            icons[e.key],
                            color: current == e.key ? accent(c) : muted,
                            size: 23,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            e.value,
                            style: TextStyle(
                              fontSize: 11,
                              color: current == e.key ? accent(c) : muted,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );
  void select(int i) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      visited.add(i);
      current = i;
    });
  }
}
