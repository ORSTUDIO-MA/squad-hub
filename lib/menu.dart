import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import 'data.dart';
import 'help.dart';
import 'plans.dart';
import 'support.dart';
import 'avatar.dart';
import 'perks.dart';
import 'ranking.dart';
import 'social.dart';
import 'tournaments.dart';
import 'ui.dart';

const appUrl = 'https://orstudio-ma.github.io/squad-hub/';

const appRules = [
  ('الاحترام', 'ممنوع السب، العنصرية، التحرش والإزعاج.'),
  ('بلا غش', 'ممنوع الهاك ولا بيع برامج الغش.'),
  ('بلا نصب', 'ممنوع بيع الحسابات ولا طلب الفلوس من اللاعبين.'),
  ('الخصوصية', 'ما تطلبش وما تشاركش كلمة السر، رقم الهاتف ولا معلومات شخصية.'),
  ('التصاور والأسماء', 'خاصهم يكونو محترمين وديالك، بلا انتحال شخصية.'),
  ('الإعلانات', 'الإعلان خاصو يكون على اللعب فقط.'),
  ('البلاغات', 'يلا شفتي شي مخالفة بلغ عليها. المخالف يقدر يتحظر.'),
];

const privacy = [
  ('شنو كنخزنو', 'الإيميل، معلومات البروفايل، التصاور، الرسائل وآخر مرة كنتي متصل.'),
  ('شكون كيشوف', 'الإعلانات كيشوفها أي واحد. البروفايل كيشوفوه اللي عندهم حساب.'),
  ('الرسائل', 'ماشي مشفرة من طرف لطرف. ما تصيفطش فيها حوايج سرية.'),
  ('المسح', 'تقدر تمسح حسابك من "حسابي". الرسائل اللي صيفطتي كتبقى فالمحادثات.'),
];

class TextPage extends StatelessWidget {
  final String title;
  final String icon;
  final List<(String, String)> items;
  const TextPage({super.key, required this.title, required this.icon, required this.items});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: brandBar(),
        body: ListView(padding: const EdgeInsets.all(12), children: [
          Center(child: AppIcon(icon, size: 72)),
          Text(title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
          const SizedBox(height: 12),
          for (var i = 0; i < items.length; i++)
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              decoration: cardBox(),
              child: ListTile(
                leading: CircleAvatar(backgroundColor: purple, child: Text('${i + 1}')),
                title: Text(items[i].$1, style: const TextStyle(fontWeight: FontWeight.w900)),
                subtitle: Text(items[i].$2, style: const TextStyle(height: 1.6)),
              ),
            ),
        ]),
      );
}

/// تواصل معنا: الحسابات كيحطهم الأدمين
class ContactScreen extends StatefulWidget {
  const ContactScreen({super.key});
  @override
  State<ContactScreen> createState() => _ContactScreenState();
}

class _ContactScreenState extends State<ContactScreen> {
  final stream = db.doc('config/links').snapshots();

  Widget link(IconData icon, Color color, String title, String value, String url) => Container(
        margin: const EdgeInsets.only(bottom: 10),
        decoration: cardBox(color),
        child: ListTile(
          leading: Icon(icon, color: color, size: 32),
          title: Text(title, style: const TextStyle(fontWeight: FontWeight.w900)),
          subtitle: Text(value.isEmpty ? 'قريباً' : value,
              textDirection: TextDirection.ltr, textAlign: TextAlign.right),
          trailing: value.isEmpty ? null : const Icon(Icons.open_in_new),
          onTap: value.isEmpty
              ? null
              : () => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: brandBar(),
        body: StreamBuilder(
          stream: stream,
          builder: (context, snap) {
            final d = snap.data?.data() ?? {};
            String v(String k) => '${d[k] ?? ''}'.trim();
            final insta = v('instagram').replaceAll('@', '');
            final tiktok = v('tiktok').replaceAll('@', '');
            final whatsapp = v('whatsapp').replaceAll(RegExp(r'[^0-9]'), '');
            return ListView(padding: const EdgeInsets.all(12), children: [
              const Text('تواصل معنا',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
              const SizedBox(height: 12),
              link(Icons.camera_alt, const Color(0xFFE1306C), 'Instagram', insta,
                  'https://instagram.com/$insta'),
              link(Icons.music_note, cyan, 'TikTok', tiktok, 'https://tiktok.com/@$tiktok'),
              link(Icons.phone, const Color(0xFF25D366), 'WhatsApp', whatsapp,
                  'https://wa.me/$whatsapp'),
              link(Icons.email, gold, 'Email', v('email'), 'mailto:${v('email')}'),
            ]);
          },
        ),
      );
}

/// القائمة (ثلاثة شرطات)
class AppMenu extends StatelessWidget {
  const AppMenu({super.key});

  @override
  Widget build(BuildContext context) {
    void open(Widget page) =>
        Navigator.push(context, MaterialPageRoute(builder: (_) => page));

    Widget shortcut(String icon, String title, Widget page) => Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: () => open(page),
            child: Ink(
              decoration: cardBox(purple),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                AppIcon(icon, size: 36),
                const SizedBox(height: 6),
                Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
              ]),
            ),
          ),
        );

    Widget item(String icon, String title, VoidCallback onTap) => ListTile(
          dense: true,
          leading: AppIcon(icon, size: 28),
          title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
          trailing: const Icon(Icons.arrow_forward_ios, size: 14, color: muted),
          onTap: onTap,
        );

    Widget section(String title, List<Widget> children) => Container(
          margin: const EdgeInsets.fromLTRB(12, 12, 12, 0),
          decoration: cardBox(),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: Text(title,
                  style: const TextStyle(
                      color: cyan, fontSize: 12, fontWeight: FontWeight.w900)),
            ),
            ...children,
          ]),
        );

    return Drawer(
      backgroundColor: navy,
      child: SafeArea(
        child: ListView(padding: const EdgeInsets.only(bottom: 20), children: [
          const MenuHeader(),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
            child: GridView.count(
              crossAxisCount: 2,
              childAspectRatio: 1.45,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                shortcut('trophy', 'البطولات', const TournamentsScreen()),
                shortcut('crown', 'الترتيب', const RankingScreen()),
                shortcut('players', 'الأصدقاء', const FriendsScreen()),
                shortcut('gift', 'الاشتراكات', const PlansScreen()),
              ],
            ),
          ),
          section('المساعدة', [
            item('chat', 'الدعم المباشر', () => openSupportChat(context)),
            item('support', 'مركز المساعدة', () => open(const HelpScreen())),
            item('send', 'تواصل معنا', () => open(const ContactScreen())),
          ]),
          section('التطبيق', [
            item(
                'rules',
                'قوانين التطبيق',
                () => open(
                    const TextPage(title: 'قوانين التطبيق', icon: 'rules', items: appRules))),
            item(
                'lock',
                'الخصوصية',
                () => open(const TextPage(title: 'الخصوصية', icon: 'lock', items: privacy))),
            item('copy', 'شارك التطبيق', () async {
              await Clipboard.setData(const ClipboardData(text: appUrl));
              if (context.mounted) toast(context, 'تنسخ الرابط');
            }),
          ]),
          const SizedBox(height: 12),
          TextButton.icon(
              icon: const AppIcon('logout', size: 22),
              label: const Text('خروج'),
              onPressed: () => FirebaseAuth.instance.signOut()),
          const Padding(
            padding: EdgeInsets.all(8),
            child: Text('Squad Hub $appVersion · OR STUDIO',
                textAlign: TextAlign.center,
                textDirection: TextDirection.ltr,
                style: TextStyle(color: muted, fontSize: 12)),
          ),
        ]),
      ),
    );
  }
}

/// بطاقتك فأعلى القائمة
class MenuHeader extends StatefulWidget {
  const MenuHeader({super.key});
  @override
  State<MenuHeader> createState() => _MenuHeaderState();
}

class _MenuHeaderState extends State<MenuHeader> {
  final stream = db.doc('users/$uid').snapshots();

  @override
  Widget build(BuildContext context) => StreamBuilder(
        stream: stream,
        builder: (context, snap) {
          final me = snap.data?.data() ?? {};
          final name = '${me['name'] ?? ''}';
          return Container(
            margin: const EdgeInsets.fromLTRB(12, 12, 12, 0),
            padding: const EdgeInsets.all(14),
            decoration: heroBox(),
            child: Row(children: [
              Avatar(
                  id: uid,
                  name: name,
                  photo: me['photo'] as String?,
                  frame: me['frame'] as String?,
                  size: 60),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  PlanName(uid, name,
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
                  Text('ID: ${me['gameId'] ?? ''}',
                      style: const TextStyle(color: cyan, fontSize: 12)),
                ]),
              ),
              const Image(image: AssetImage('assets/logo.png'), width: 40, height: 40),
            ]),
          );
        },
      );
}
