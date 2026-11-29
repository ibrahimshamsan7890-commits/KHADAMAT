// KHADAMAT CUSTOMER UI V3 — existing auth and live catalog are preserved.
import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/khadamat_brand_hero.dart';
import '../../catalog/data/catalog_api.dart';
import '../../catalog/presentation/catalog_pages.dart';

class CustomerShell extends StatefulWidget {
  const CustomerShell({
    super.key,
    required this.email,
    required this.onLogout,
    this.catalogApi,
  });

  final String email;
  final Future<void> Function() onLogout;
  final CatalogApi? catalogApi;

  @override
  State<CustomerShell> createState() => _CustomerShellState();
}

class _CustomerShellState extends State<CustomerShell> {
  int _selectedTab = 0;
  late final CatalogApi _api = widget.catalogApi ?? CatalogApi();

  void _selectTab(int index) {
    if (index == _selectedTab) return;
    setState(() => _selectedTab = index);
  }

  @override
  void dispose() {
    if (widget.catalogApi == null) _api.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      SectorHomePage(api: _api, onOpenAll: () => _selectTab(1)),
      AllServicesPage(api: _api),
      _CustomerAccountPage(email: widget.email, onLogout: widget.onLogout),
    ];

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: AppColors.palladian,
        body: SafeArea(
          bottom: false,
          // IndexedStack marks inactive tabs as offstage.
          // This preserves tab state while keeping hidden pages out of
          // find.text(...), accessibility, and user-facing focus traversal.
          // Each tab still animates in with the AnimatedSlide/Opacity below.
          child: IndexedStack(
            index: _selectedTab,
            children: [
              for (var index = 0; index < pages.length; index++)
                AnimatedSlide(
                  duration: const Duration(milliseconds: 260),
                  curve: Curves.easeOutCubic,
                  offset: _selectedTab == index
                      ? Offset.zero
                      : const Offset(0.025, 0),
                  child: AnimatedOpacity(
                    duration: const Duration(milliseconds: 240),
                    curve: Curves.easeInOutCubic,
                    opacity: _selectedTab == index ? 1 : 0,
                    child: IgnorePointer(
                      ignoring: _selectedTab != index,
                      child: ExcludeSemantics(
                        excluding: _selectedTab != index,
                        child: pages[index],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        bottomNavigationBar: SafeArea(
          top: false,
          child: Container(
            margin: const EdgeInsets.fromLTRB(16, 3, 16, 9),
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: AppColors.softWhite,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: AppColors.oatmeal),
              boxShadow: [
                BoxShadow(
                  color: AppColors.abyssalBlue.withValues(alpha: 0.09),
                  blurRadius: 20,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Row(
              children: [
                _BottomDestination(
                  title: 'الرئيسية',
                  icon: Icons.home_rounded,
                  selected: _selectedTab == 0,
                  onTap: () => _selectTab(0),
                ),
                _BottomDestination(
                  title: 'الخدمات',
                  icon: Icons.grid_view_rounded,
                  selected: _selectedTab == 1,
                  onTap: () => _selectTab(1),
                ),
                _BottomDestination(
                  title: 'حسابي',
                  icon: Icons.person_outline_rounded,
                  selected: _selectedTab == 2,
                  onTap: () => _selectTab(2),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BottomDestination extends StatelessWidget {
  const _BottomDestination({
    required this.title,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Semantics(
        button: true,
        selected: selected,
        label: title,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOutCubic,
            height: 62,
            decoration: BoxDecoration(
              color: selected ? AppColors.blueFantastic : AppColors.softWhite,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                AnimatedScale(
                  duration: const Duration(milliseconds: 240),
                  curve: Curves.easeOutBack,
                  scale: selected ? 1.08 : 1,
                  child: Icon(
                    icon,
                    color: selected
                        ? AppColors.champagne
                        : AppColors.blueFantastic,
                    size: 23,
                  ),
                ),
                const SizedBox(height: 4),
                AnimatedDefaultTextStyle(
                  duration: const Duration(milliseconds: 240),
                  style: TextStyle(
                    color: selected
                        ? AppColors.softWhite
                        : AppColors.blueFantastic,
                    fontSize: 12,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  ),
                  child: Text(title),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CustomerAccountPage extends StatefulWidget {
  const _CustomerAccountPage({required this.email, required this.onLogout});
  final String email;
  final Future<void> Function() onLogout;

  @override
  State<_CustomerAccountPage> createState() => _CustomerAccountPageState();
}

class _CustomerAccountPageState extends State<_CustomerAccountPage> {
  bool _busy = false;
  String? _error;

  Future<void> _signOut() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.onLogout();
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'تعذر تسجيل الخروج. حاول مرة أخرى.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 30),
      children: [
        const KhadamatBrandHero(
          eyebrow: 'KHADAMAT',
          title: 'حسابي',
          subtitle: 'ملفك الشخصي ومعلومات حسابك في مكان واحد.',
        ),
        const SizedBox(height: 22),
        const Text(
          'معلومات الحساب',
          style: TextStyle(
            color: AppColors.abyssalBlue,
            fontSize: 19,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(19),
          decoration: BoxDecoration(
            color: AppColors.softWhite,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.oatmeal),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(
                    Icons.alternate_email_rounded,
                    color: AppColors.truffleTrouble,
                    size: 19,
                  ),
                  SizedBox(width: 8),
                  Text(
                    'البريد الإلكتروني',
                    style: TextStyle(
                      color: AppColors.truffleTrouble,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SelectableText(
                widget.email,
                textDirection: TextDirection.ltr,
                textAlign: TextAlign.left,
                style: const TextStyle(
                  color: AppColors.abyssalBlue,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        if (_error != null) ...[
          Text(
            _error!,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.truffleTrouble),
          ),
          const SizedBox(height: 12),
        ],
        SizedBox(
          height: 54,
          child: OutlinedButton.icon(
            onPressed: _busy ? null : _signOut,
            icon: const Icon(Icons.logout_rounded, size: 20),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.abyssalBlue,
              backgroundColor: AppColors.softWhite,
              side: const BorderSide(color: AppColors.gold, width: 1.4),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            label: Text(
              _busy ? 'جارٍ تسجيل الخروج...' : 'تسجيل الخروج',
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ),
      ],
    );
  }
}
