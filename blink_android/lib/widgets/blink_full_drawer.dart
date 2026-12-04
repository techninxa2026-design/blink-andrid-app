import 'package:flutter/material.dart';
import '../core/theme.dart';

/// The feature navigation drawer from the original Blink web experience.
/// It complements (rather than replaces) the five-button bottom navigation.
class BlinkFullDrawer extends StatelessWidget {
  const BlinkFullDrawer({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Drawer(
      width: MediaQuery.sizeOf(context).width * .86,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      child: SafeArea(
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(18, 12, 10, 12),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft, end: Alignment.bottomRight,
                  colors: [Color(0xFF34222B),
                    Color(0xFF9E3E31),BlinkColors.orange],
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          constraints: const BoxConstraints(maxWidth: 165),
                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(10)),
                          child: Image.asset('assets/branding/final.png',
                            height: 25, fit: BoxFit.contain,
                            semanticLabel: 'Blink official logo'),
                        ),
                        const SizedBox(height: 7),
                        const Text('YOUR BLINK UNIVERSE',
                          style: TextStyle(color: Color(0xFFFFD0AD),
                            letterSpacing: 1.6,
                            fontSize: 9.5,fontWeight: FontWeight.w900)),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, color: Colors.white),
                    tooltip: 'Close drawer',
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: colors.outlineVariant),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(10, 10, 10, 22),
                children: const [
                  _DrawerSection('FEED & CREATION'),
                  _DrawerLink('Home', Icons.home_rounded, '/home'),
                  _DrawerLink('Public Moments', Icons.public_rounded, '/moments'),
                  _DrawerLink('My Moments', Icons.photo_library_outlined, '/moments/mine'),
                  _DrawerLink('Reels', Icons.smart_display_outlined, '/reels'),
                  _DrawerLink('Capture', Icons.camera_alt_outlined, '/capture'),
                  _DrawerSection('CONNECT'),
                  _DrawerLink('Inbox & Messages', Icons.chat_bubble_outline_rounded, '/inbox'),
                  _DrawerLink('Friends', Icons.people_outline_rounded, '/people/friends'),
                  _DrawerLink('Discover People', Icons.person_search_outlined, '/people'),
                  _DrawerLink('Check-Ins', Icons.waving_hand_outlined, '/checkins'),
                  _DrawerLink('IRL Plans', Icons.event_available_outlined, '/irl'),
                  _DrawerSection('EXPLORE BLINK'),
                  _DrawerLink('Space & Explore', Icons.explore_outlined, '/explore'),
                  _DrawerLink('Blink Secrets', Icons.quiz_outlined, '/secrets'),
                  _DrawerLink('Blink Hearts', Icons.favorite_border_rounded, '/hearts'),
                  _DrawerLink('Blink Exchange', Icons.swap_horiz_rounded, '/exchange'),
                  _DrawerLink('Creator Tasks', Icons.task_alt_outlined, '/tasks'),
                  _DrawerLink('Creator Dashboard', Icons.dashboard_outlined, '/creator'),
                  _DrawerLink('Business Match', Icons.business_center_outlined, '/business'),
                  _DrawerLink('BP Wallet', Icons.stars_outlined, '/wallet'),
                  _DrawerSection('MY BLINK'),
                  _DrawerLink('My Profile', Icons.account_circle_outlined, '/profile'),
                  _DrawerLink('Friend Requests', Icons.person_add_alt_1_outlined, '/people/requests'),
                  _DrawerLink('Notifications', Icons.notifications_none_rounded, '/notifications'),
                  _DrawerLink('Settings', Icons.settings_outlined, '/settings'),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DrawerSection extends StatelessWidget {
  const _DrawerSection(this.title);
  final String title;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(12, 14, 12, 7),
    child: Row(children: [
      Container(width: 7,height: 7,
        decoration: const BoxDecoration(
          color: BlinkColors.orange,shape: BoxShape.circle)),
      const SizedBox(width: 9),
      Expanded(child: Text(title, style: TextStyle(
        color: Theme.of(context).colorScheme.primary,fontSize: 10.5,
        fontWeight: FontWeight.w900,letterSpacing: 1.4))),
      Expanded(child: Divider(color: Theme.of(context).colorScheme.outlineVariant)),
    ]),
  );
}

class _DrawerLink extends StatelessWidget {
  const _DrawerLink(this.title, this.icon, this.route);
  final String title;
  final IconData icon;
  final String route;

  @override
  Widget build(BuildContext context) {
    final selected = ModalRoute.of(context)?.settings.name == route;
    final scheme = Theme.of(context).colorScheme;
    final night = Theme.of(context).brightness == Brightness.dark;
    final baseAccent = route.startsWith('/business') ? const Color(0xFF1A6470)
      : route.startsWith('/irl') ? const Color(0xFF047F93)
      : route.startsWith('/exchange') ? const Color(0xFF574DB3)
      : route.startsWith('/hearts') || route.startsWith('/people')
        ? const Color(0xFFE63B66)
      : BlinkColors.orangeDark;
    final accent = night ? Color.lerp(baseAccent, Colors.white, .38)! : baseAccent;
    return Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Material(
      color: selected ? Color.alphaBlend(accent.withValues(alpha: .14), scheme.surface) : scheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(13),
        side: BorderSide(color: selected ? accent.withValues(alpha: .55) : scheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
      dense: true,
      minTileHeight: 50,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      leading: Container(
        width: 34, height: 34,
        decoration: BoxDecoration(
          color: accent.withValues(alpha: .10),
          borderRadius: BorderRadius.circular(12)),
        child: Icon(icon, size: 20, color: accent),
      ),
      title: Text(title, style: TextStyle(
        color: scheme.onSurface,
            fontSize: 13, fontWeight: FontWeight.w700)),
      trailing: selected
        ? Icon(Icons.circle_rounded, size: 10, color: accent)
        : Icon(Icons.chevron_right_rounded, size: 17, color: accent),
      onTap: () {
        final navigator = Navigator.of(context);
        navigator.pop();
        if (!selected) navigator.pushNamed(route);
      },
      ),
    ),
  );
  }
}
