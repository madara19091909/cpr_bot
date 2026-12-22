import 'operations.dart';
import 'admin_rally.dart';
import 'rally.dart';
import 'admin_worlds.dart';
import 'journeys.dart';
import 'navigation.dart';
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

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: ink,
    ),
  );
  runApp(const Startup());
}

class Startup extends StatefulWidget {
  const Startup({super.key});
  @override
  State<Startup> createState() => _StartupState();
}

class _StartupState extends State<Startup> {
  late Future<FirebaseApp> start = Firebase.initializeApp();
  @override
  Widget build(BuildContext c) => FutureBuilder<FirebaseApp>(
    future: start,
    builder: (c, snapshot) {
      if (snapshot.hasData) return const DamarApp();
      return MaterialApp(
        debugShowCheckedModeBanner: false,
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: design(crimson),
        home:
            snapshot.hasError
                ? Scaffold(
                  body: SafeArea(
                    child: Blank(
                      icon: Icons.cloud_off_outlined,
                      title: 'تعذّر بدء التطبيق',
                      detail:
                          'حاول مرة ثانية. إذا استمر الخطأ، خلّي الإدارة تراجع إعدادات Firebase.',
                      action: FilledButton(
                        onPressed:
                            () => setState(() {
                              start = Firebase.initializeApp();
                            }),
                        child: const Text('إعادة المحاولة'),
                      ),
                    ),
                  ),
                )
                : const StartView('تجهيز التطبيق'),
      );
    },
  );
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
        themeAnimationDuration: Duration.zero,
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
          padding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: AutofillGroup(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const BannerPanel(
                    padding: EdgeInsets.symmetric(horizontal: 20, vertical: 28),
                    child: Row(
                      children: [
                        Mark(size: 46),
                        SizedBox(width: 12),
                        Flexible(child: Text('DAMAR', style: eyebrow)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    signup ? 'حساب جديد' : 'أهلاً بعودتك',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 29,
                      height: 1.5,
                    ),
                  ),
                  Text(
                    signup
                        ? 'أنشئ حسابك حتى تنضم للمجتمع.'
                        : 'سجّل دخولك حتى تتابع عالمك.',
                    style: const TextStyle(color: muted),
                  ),
                  const SizedBox(height: 22),
                  TextField(
                    controller: mail,
                    enabled: !busy,
                    textInputAction: TextInputAction.next,
                    autocorrect: false,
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
                    enabled: !busy,
                    onSubmitted: (_) => submit(),
                    autocorrect: false,
                    enableSuggestions: false,
                    obscureText: hidden,
                    textDirection: TextDirection.ltr,
                    autofillHints: [
                      signup
                          ? AutofillHints.newPassword
                          : AutofillHints.password,
                    ],
                    decoration: InputDecoration(
                      labelText: 'كلمة المرور',
                      prefixIcon: const Icon(Icons.lock_outline),
                      suffixIcon: IconButton(
                        tooltip:
                            hidden ? 'إظهار كلمة المرور' : 'إخفاء كلمة المرور',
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
                      child: Text(
                        error,
                        style: const TextStyle(color: crimson),
                      ),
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
                  if (!signup)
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
                                  await widget.store.auth
                                      .sendPasswordResetEmail(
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
                  const SizedBox(height: 10),
                  const Text(
                    'ANDROID    /    $edition',
                    textDirection: TextDirection.ltr,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'DamarLatin',
                      fontSize: 10,
                      color: muted,
                      letterSpacing: 1.4,
                    ),
                  ),
                ],
              ),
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
      final value = r.data?.snapshot.value;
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
          if (!r.hasData) return const StartView('التحقق من صلاحياتك');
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
              const BannerPanel(
                child: Row(
                  children: [
                    Mark(),
                    SizedBox(width: 12),
                    Text('DAMAR', style: eyebrow),
                  ],
                ),
              ),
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
                          if (n.isEmpty) {
                            toast(c, 'اكتب اسم العرض أولاً');
                            return;
                          }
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
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Mark(size: 64),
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
    ),
  );
}

class _ShellState extends State<Shell> {
  final _pages = <int, Widget>{};
  late bool _maintenance = widget.config.maintenance,
      _enabled = widget.config.community;
  late String _status = widget.config.status;
  int current = 0;
  Store get s => widget.store;
  late final uid = s.uid;
  late final PhoneSync phone;

  late final connection = s.connection;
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
    if (_status != widget.config.status) {
      _status = widget.config.status;
      if (_pages.containsKey(3)) _pages[3] = page(3);
    }
    if (widget.admin != old.admin ||
        widget.name != old.name ||
        _maintenance != widget.config.maintenance ||
        _enabled != widget.config.community) {
      _maintenance = widget.config.maintenance;
      _enabled = widget.config.community;
      _pages.clear();
    }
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
          config: widget.config,
        );
      case 1:
        return ClubPage(s, config: widget.config);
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
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.horizontal(left: Radius.circular(24)),
      ),
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(13),
          children: [
            BannerPanel(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 20),
              child: Row(
                children: [
                  MemberAvatar(store: s, uid: uid, name: widget.name, size: 52),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: strong,
                        ),
                        const Text(
                          'إدارة DAMAR',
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
            const Text('إدارة السيرفر', style: strong),
            gap,
            Panel([
              link(
                Icons.space_dashboard_outlined,
                'غرفة الإدارة',
                Operations(s),
              ),
              link(Icons.flag_outlined, 'إدارة التحديات', RallyConsole(s)),
              for (final (i, title, icon) in [
                (0, 'نظرة عامة', Icons.dashboard_outlined),
                (1, 'ملفات اللاعبين', Icons.sports_esports_outlined),
                (2, 'الأحداث', Icons.history),
                (3, 'رادار اللاعبين', Icons.radar),
                (4, 'الحماية', Icons.shield_outlined),
              ])
                link(icon, title, Dashboard(store: s, initialPage: i)),
              link(Icons.public_rounded, 'العوالم والتأثيرات', WorldConsole(s)),
              link(Icons.tune_rounded, 'مركز التحكم', ControlPage(store: s)),
              link(Icons.terminal, 'معاينة الأوامر', CommandBuilder(s)),
              link(
                Icons.add_location_outlined,
                'إدارة المعالم',
                Atlas(s, admin: true),
              ),
            ]),
            gap,
            const Text('إدارة التطبيق', style: strong),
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

  Future<void> shortcuts() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final entries = <ShortcutItem>[
      (title: 'الدردشة', icon: Icons.forum_outlined, action: () => select(0)),
      (title: 'النادي', icon: Icons.groups_2_outlined, action: () => select(1)),
      (
        title: 'السوق والمحفظة',
        icon: Icons.storefront_outlined,
        action: () => select(2),
      ),
      (title: 'حسابي', icon: Icons.person_outline, action: () => select(3)),
      if (!widget.config.maintenance || widget.admin) ...[
        (
          title: 'ساحة الفريق والتحديات',
          icon: Icons.flag_outlined,
          action:
              () => openPage(
                context,
                'ساحة الفريق',
                RallyPage(s, config: widget.config),
              ),
        ),
        (
          title: 'مركزي',
          icon: Icons.space_dashboard_outlined,
          action: () => openPage(context, 'مركزي', PersonalHub(s)),
        ),
        (
          title: 'دفتر الرحلات والمواقع',
          icon: Icons.backpack_outlined,
          action: () => openPage(context, 'دفتر الرحلات', Journeys(s)),
        ),
        (
          title: 'الرسائل المحفوظة',
          icon: Icons.bookmarks_outlined,
          action: () => openPage(context, 'الرسائل المحفوظة', SavedMessages(s)),
        ),
        (
          title: 'دليل الأعضاء',
          icon: Icons.people_outline,
          action: () => openPage(context, 'دليل الأعضاء', DirectoryPage(s)),
        ),
        for (final entry
            in const {
              'events': Icons.emoji_events_outlined,
              'gallery': Icons.collections_outlined,
              'polls': Icons.how_to_vote_outlined,
              'suggestions': Icons.lightbulb_outline,
            }.entries)
          (
            title: labels[entry.key]!,
            icon: entry.value,
            action:
                () => openPage(context, labels[entry.key]!, Feed(s, entry.key)),
          ),
        (
          title: 'أطلس العالم والخريطة',
          icon: Icons.map_outlined,
          action: () => openPage(context, 'أطلس العالم', Atlas(s)),
        ),
        (
          title: 'إعدادات الإشعارات',
          icon: Icons.notifications_none,
          action: () => openPage(context, 'الإشعارات', const PhonePrefs()),
        ),
        (
          title: 'مكتبة الأصوات',
          icon: Icons.graphic_eq,
          action: () => openPage(context, 'مكتبة الأصوات', Sounds(s)),
        ),
        (
          title: 'أوقات النشاط',
          icon: Icons.insights,
          action: () => openPage(context, 'أوقات النشاط', Activity(s)),
        ),
      ],
    ];
    final item = await showModalBottomSheet<ShortcutItem>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (_) => Launcher(entries),
    );
    if (mounted &&
        item != null &&
        (!widget.config.maintenance ||
            widget.admin ||
            entries.indexOf(item) < 4)) {
      item.action();
    }
  }

  @override
  Widget build(BuildContext c) {
    final compact =
        MediaQuery.viewInsetsOf(c).bottom > 0 ||
        MediaQuery.sizeOf(c).height < 470;
    final announcement = widget.config.announcement.trim();
    _pages.putIfAbsent(current, () => page(current));
    return PopScope(
      canPop: current == 0,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && current != 0) select(0);
      },
      child: Scaffold(
        drawer: widget.admin ? Builder(builder: drawer) : null,
        drawerEdgeDragWidth: 34,
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              Visibility(
                visible: MediaQuery.viewInsetsOf(c).bottom == 0,
                maintainState: true,
                child: Builder(
                  builder:
                      (d) => MainHeader(
                        index: current,
                        onAdmin:
                            widget.admin ? Scaffold.of(d).openDrawer : null,
                        onProfile: () => select(3),
                        onSearch: shortcuts,
                        avatar: MemberAvatar(
                          store: s,
                          uid: uid,
                          name: widget.name,
                          size: 40,
                        ),
                        connection: StreamBuilder<DatabaseEvent>(
                          stream: connection,
                          builder: (context, snap) {
                            final ok = snap.data?.snapshot.value == true;
                            return Tooltip(
                              message:
                                  ok
                                      ? 'متصل بقاعدة البيانات'
                                      : 'بانتظار اتصال قاعدة البيانات',
                              child: Container(
                                width: 14,
                                height: 14,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(color: ink, width: 2),
                                  color: ok ? white : crimson,
                                ),
                                child:
                                    ok
                                        ? null
                                        : const Icon(
                                          Icons.close,
                                          size: 9,
                                          color: ink,
                                        ),
                              ),
                            );
                          },
                        ),
                      ),
                ),
              ),
              if (announcement.isNotEmpty && !compact)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 2, 16, 9),
                  child: InkWell(
                    onTap:
                        () => showDialog<void>(
                          context: c,
                          builder:
                              (d) => AlertDialog(
                                title: const Text('إعلان الإدارة'),
                                scrollable: true,
                                content: SelectableText(announcement),
                                actions: [
                                  TextButton(
                                    onPressed: () => Navigator.pop(d),
                                    child: const Text('إغلاق'),
                                  ),
                                ],
                              ),
                        ),
                    child: Tile(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 9,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.campaign_outlined,
                            color: accent(c),
                            size: 19,
                          ),
                          const SizedBox(width: 9),
                          Expanded(
                            child: Text(
                              announcement,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const Icon(
                            Icons.expand_more_rounded,
                            color: muted,
                            size: 18,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              Expanded(
                child: IndexedStack(
                  index: current,
                  sizing: StackFit.expand,
                  children: [
                    for (int i = 0; i < 4; i++)
                      TickerMode(
                        enabled: i == current,
                        child: ExcludeFocus(
                          excluding: i != current,
                          child: RepaintBoundary(
                            child: _pages[i] ?? const SizedBox.shrink(),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        bottomNavigationBar:
            MediaQuery.viewInsetsOf(c).bottom > 0
                ? null
                : DamarBar(index: current, select: select),
      ),
    );
  }

  void select(int i) {
    FocusManager.instance.primaryFocus?.unfocus();
    if (i != current) setState(() => current = i);
  }
}
