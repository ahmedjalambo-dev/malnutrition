// Developer credit shown in the footer. The one place to change the name or
// a profile link.
//
// Tapping a link opens it in the platform's app or the browser; the app
// itself makes no network calls (no internet permission on Android).
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import 'links/open_link_io.dart'
    if (dart.library.js_interop) 'links/open_link_web.dart';

const String developerNameEn = 'Ahmed Jalambo';
const String developerNameAr = 'أحمد جلمبو';

/// The developer's name in the app's language.
String developerName(bool arabic) => arabic ? developerNameAr : developerNameEn;

class DeveloperLink {
  final String id;
  final String label;
  final FaIconData icon;
  final String url;
  const DeveloperLink(this.id, this.label, this.icon, this.url);
}

// Order by priority: professional first, then direct contact, then social.
const List<DeveloperLink> developerLinks = [
  DeveloperLink('linkedin', 'LinkedIn', FontAwesomeIcons.linkedinIn,
      'https://www.linkedin.com/in/ahmed-jalambo/'),
  DeveloperLink('email', 'Email', FontAwesomeIcons.solidEnvelope,
      'mailto:ahmedjalambo.dev@gmail.com'),
  DeveloperLink('whatsapp', 'WhatsApp', FontAwesomeIcons.whatsapp,
      'https://wa.me/970567450493'),
  DeveloperLink('telegram', 'Telegram', FontAwesomeIcons.telegram,
      'https://t.me/ahmedjalambo_dev'),
  DeveloperLink('github', 'GitHub', FontAwesomeIcons.github,
      'https://github.com/ahmedjalambo-dev'),
  DeveloperLink('facebook', 'Facebook', FontAwesomeIcons.facebookF,
      'https://www.facebook.com/ahmedjalambo.dev'),
  DeveloperLink('instagram', 'Instagram', FontAwesomeIcons.instagram,
      'https://www.instagram.com/jalambo_ahmed/'),
];

/// Opens a link outside the app (Android: MainActivity.kt; web: a new tab).
/// Tests replace it with a fake.
Future<bool> Function(Uri url) openExternalUrl = openLinkOnPlatform;
