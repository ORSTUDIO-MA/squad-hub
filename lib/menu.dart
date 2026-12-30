import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import 'data.dart';
import 'help.dart';
import 'plans.dart';
import 'support.dart';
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
    Widget item(String icon, String title, VoidCallback onTap) => ListTile(
          leading: AppIcon(icon, size: 30),
          title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
          trailing: const Icon(Icons.arrow_forward_ios, size: 14, color: muted),
          onTap: onTap,
        );
    return Drawer(
      backgroundColor: navy,
      child: SafeArea(
        child: ListView(children: [
          const Padding(padding: EdgeInsets.all(16), child: BrandHeader(logo: 80)),
          const Divider(),
          item('chat', 'الدعم المباشر', () => openSupportChat(context)),
          item('support', 'مركز المساعدة', () => open(const HelpScreen())),
          item(
              'rules',
              'قوانين التطبيق',
              () => open(
                  const TextPage(title: 'قوانين التطبيق', icon: 'rules', items: appRules))),
          item(
              'lock',
              'الخصوصية',
              () => open(const TextPage(title: 'الخصوصية', icon: 'lock', items: privacy))),
          item('send', 'تواصل معنا', () => open(const ContactScreen())),
          item('crown', 'الاشتراكات', () => open(const PlansScreen())),
          item('copy', 'شارك التطبيق', () async {
            await Clipboard.setData(const ClipboardData(text: appUrl));
            if (context.mounted) toast(context, 'تنسخ الرابط');
          }),
          const Divider(),
          item('logout', 'خروج', () => FirebaseAuth.instance.signOut()),
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text('Squad Hub $appVersion\nOR STUDIO',
                textAlign: TextAlign.center,
                textDirection: TextDirection.ltr,
                style: TextStyle(color: muted, height: 1.6)),
          ),
        ]),
      ),
    );
  }
}
