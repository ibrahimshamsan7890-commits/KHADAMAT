// KHADAMAT CATALOG UI V3 — live Django catalog with refreshed presentation.
import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/khadamat_brand_hero.dart';
import '../data/catalog_api.dart';

const _surface = AppColors.softWhite;
const _text = AppColors.abyssalBlue;
const _muted = AppColors.blueFantastic;
const _border = AppColors.oatmeal;

String? _sectorImage(String slug) {
  const images = <String, String>{
    'marketing-media': 'assets/images/sector_marketing.webp',
    'production-design': 'assets/images/sector_design.webp',
    'software-technology': 'assets/images/sector_technology.webp',
    'business-consulting': 'assets/images/sector_business.webp',
  };
  return images[slug];
}

class _CatalogHomeData {
  const _CatalogHomeData(this.sectors, this.services);
  final List<CatalogSector> sectors;
  final List<CatalogService> services;
}

class SectorHomePage extends StatefulWidget {
  const SectorHomePage({super.key, required this.api, required this.onOpenAll});
  final CatalogApi api;
  final VoidCallback onOpenAll;

  @override
  State<SectorHomePage> createState() => _SectorHomePageState();
}

class _SectorHomePageState extends State<SectorHomePage> {
  late Future<_CatalogHomeData> _future;

  Future<_CatalogHomeData> _load() async {
    final sectors = await widget.api.getSectors();
    final services = await widget.api.getServices();
    return _CatalogHomeData(sectors, services);
  }

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<void> _refresh() async {
    final next = _load();
    setState(() => _future = next);
    try {
      await next;
    } catch (_) {
      // FutureBuilder displays the error and offers a retry button.
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_CatalogHomeData>(
      future: _future,
      builder: (context, snapshot) {
        return RefreshIndicator(
          color: AppColors.gold,
          onRefresh: _refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
            children: [
              const _PageHeader(
                eyebrow: 'KHADAMAT',
                title: 'اكتشف خدماتنا',
                subtitle: 'اختر القطاع المناسب، وتصفّح خدماته بسهولة.',
              ),
              const SizedBox(height: 24),
              if (snapshot.connectionState != ConnectionState.done)
                const _LoadingSection()
              else if (snapshot.hasError)
                _CatalogError(
                  message: snapshot.error.toString(),
                  onRetry: _refresh,
                )
              else if (snapshot.data == null || snapshot.data!.sectors.isEmpty)
                const _EmptySection(message: 'لا توجد قطاعات متاحة حاليًا.')
              else ...[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'القطاعات',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        color: _text,
                      ),
                    ),
                    TextButton(
                      onPressed: widget.onOpenAll,
                      child: const Text(
                        'عرض جميع الخدمات',
                        style: TextStyle(color: _muted),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                ...snapshot.data!.sectors.map((sector) {
                  final count = snapshot.data!.services
                      .where((service) => service.sectorId == sector.id)
                      .length;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: _SectorCard(
                      sector: sector,
                      servicesCount: count,
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => SectorServicesPage(
                            api: widget.api,
                            sector: sector,
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _SectorCard extends StatelessWidget {
  const _SectorCard({
    required this.sector,
    required this.servicesCount,
    required this.onTap,
  });
  final CatalogSector sector;
  final int servicesCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final image = _sectorImage(sector.slug);
    final artworkSize = MediaQuery.sizeOf(context).width < 380 ? 98.0 : 112.0;
    return Material(
      color: _surface,
      elevation: 1.2,
      shadowColor: AppColors.abyssalBlue.withValues(alpha: 0.13),
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            border: Border.all(
              color: AppColors.oatmeal.withValues(alpha: 0.70),
            ),
            borderRadius: BorderRadius.circular(22),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsetsDirectional.only(start: 3),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        sector.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          height: 1.35,
                          color: _text,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.palladian,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '$servicesCount ${servicesCount == 1 ? 'خدمة' : 'خدمات'}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: _muted,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(height: 13),
                      const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'استعرض الخدمات',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: AppColors.truffleTrouble,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          SizedBox(width: 4),
                          Icon(
                            Icons.arrow_back_rounded,
                            color: AppColors.truffleTrouble,
                            size: 16,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: SizedBox(
                  width: artworkSize,
                  height: artworkSize,
                  child: image == null
                      ? const ColoredBox(
                          color: AppColors.palladian,
                          child: Center(
                            child: Icon(
                              Icons.category_outlined,
                              color: AppColors.blueFantastic,
                              size: 38,
                            ),
                          ),
                        )
                      : Image.asset(
                          image,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) {
                            return const ColoredBox(
                              color: AppColors.palladian,
                              child: Center(
                                child: Icon(
                                  Icons.category_outlined,
                                  color: AppColors.blueFantastic,
                                ),
                              ),
                            );
                          },
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class AllServicesPage extends StatefulWidget {
  const AllServicesPage({super.key, required this.api});
  final CatalogApi api;
  @override
  State<AllServicesPage> createState() => _AllServicesPageState();
}

class _AllServicesPageState extends State<AllServicesPage> {
  late Future<List<CatalogService>> _future;
  @override
  void initState() {
    super.initState();
    _future = widget.api.getServices();
  }

  Future<void> _refresh() async {
    final next = widget.api.getServices();
    setState(() => _future = next);
    try {
      await next;
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<CatalogService>>(
      future: _future,
      builder: (context, snapshot) {
        return RefreshIndicator(
          color: AppColors.gold,
          onRefresh: _refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
            children: [
              const _PageHeader(
                eyebrow: 'KHADAMAT',
                title: 'جميع الخدمات',
                subtitle: 'تصفّح خدماتنا، ثم افتح تفاصيل الخدمة التي تهمك.',
              ),
              const SizedBox(height: 24),
              if (snapshot.connectionState != ConnectionState.done)
                const _LoadingSection()
              else if (snapshot.hasError)
                _CatalogError(
                  message: snapshot.error.toString(),
                  onRetry: _refresh,
                )
              else if (snapshot.data == null || snapshot.data!.isEmpty)
                const _EmptySection(message: 'لا توجد خدمات متاحة حاليًا.')
              else
                ...snapshot.data!.map(
                  (service) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _ServiceCard(
                      service: service,
                      onTap: () =>
                          _openService(context, widget.api, service.id),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class SectorServicesPage extends StatefulWidget {
  const SectorServicesPage({
    super.key,
    required this.api,
    required this.sector,
  });
  final CatalogApi api;
  final CatalogSector sector;
  @override
  State<SectorServicesPage> createState() => _SectorServicesPageState();
}

class _SectorServicesPageState extends State<SectorServicesPage> {
  late Future<List<CatalogService>> _future;

  @override
  void initState() {
    super.initState();
    _future = widget.api.getServices(sectorId: widget.sector.id);
  }

  Future<void> _refresh() async {
    final next = widget.api.getServices(sectorId: widget.sector.id);
    setState(() => _future = next);
    try {
      await next;
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: AppColors.palladian,
        appBar: AppBar(
          backgroundColor: AppColors.softWhite,
          foregroundColor: _text,
          title: Text(
            widget.sector.name,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
          ),
        ),
        body: FutureBuilder<List<CatalogService>>(
          future: _future,
          builder: (context, snapshot) => RefreshIndicator(
            color: AppColors.gold,
            onRefresh: _refresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 30),
              children: [
                if (_sectorImage(widget.sector.slug) != null)
                  Center(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: Image.asset(
                        _sectorImage(widget.sector.slug)!,
                        width: 185,
                        height: 145,
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                const SizedBox(height: 20),
                Text(
                  widget.sector.name,
                  style: const TextStyle(
                    color: _text,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (widget.sector.description.trim().isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(
                    widget.sector.description,
                    style: const TextStyle(color: _muted, height: 1.6),
                  ),
                ],
                const SizedBox(height: 20),
                if (snapshot.connectionState != ConnectionState.done)
                  const _LoadingSection()
                else if (snapshot.hasError)
                  _CatalogError(
                    message: snapshot.error.toString(),
                    onRetry: _refresh,
                  )
                else if (snapshot.data == null || snapshot.data!.isEmpty)
                  const _EmptySection(
                    message: 'لا توجد خدمات متاحة في هذا القطاع.',
                  )
                else
                  ...snapshot.data!.map(
                    (service) => Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _ServiceCard(
                        service: service,
                        onTap: () =>
                            _openService(context, widget.api, service.id),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

void _openService(BuildContext context, CatalogApi api, int id) {
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => ServiceDetailPage(api: api, serviceId: id),
    ),
  );
}

class ServiceDetailPage extends StatefulWidget {
  const ServiceDetailPage({
    super.key,
    required this.api,
    required this.serviceId,
  });
  final CatalogApi api;
  final int serviceId;
  @override
  State<ServiceDetailPage> createState() => _ServiceDetailPageState();
}

class _ServiceDetailPageState extends State<ServiceDetailPage> {
  late Future<CatalogService> _future;
  @override
  void initState() {
    super.initState();
    _future = widget.api.getService(widget.serviceId);
  }

  Future<void> _refresh() async {
    final next = widget.api.getService(widget.serviceId);
    setState(() => _future = next);
    try {
      await next;
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: AppColors.palladian,
        appBar: AppBar(
          backgroundColor: AppColors.softWhite,
          foregroundColor: _text,
          title: const Text(
            'تفاصيل الخدمة',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
        ),
        body: FutureBuilder<CatalogService>(
          future: _future,
          builder: (context, snapshot) {
            final service = snapshot.data;
            return ListView(
              padding: const EdgeInsets.all(22),
              children: [
                if (snapshot.connectionState != ConnectionState.done)
                  const _LoadingSection()
                else if (snapshot.hasError)
                  _CatalogError(
                    message: snapshot.error.toString(),
                    onRetry: _refresh,
                  )
                else if (service != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    service.sectorName,
                    style: const TextStyle(
                      color: AppColors.truffleTrouble,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    service.name,
                    style: const TextStyle(
                      color: _text,
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 24),
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: _surface,
                      border: Border.all(color: _border),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      service.description.trim().isNotEmpty
                          ? service.description
                          : service.shortDescription.trim().isNotEmpty
                          ? service.shortDescription
                          : 'سيتم إضافة تفاصيل هذه الخدمة من لوحة الإدارة.',
                      style: const TextStyle(
                        color: _muted,
                        height: 1.75,
                        fontSize: 15,
                      ),
                    ),
                  ),
                  const SizedBox(height: 22),
                  const Text(
                    'تقديم طلب لهذه الخدمة سيتاح بعد اكتمال النماذج الديناميكية.',
                    style: TextStyle(color: _muted, fontSize: 13, height: 1.65),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _ServiceCard extends StatelessWidget {
  const _ServiceCard({required this.service, required this.onTap});
  final CatalogService service;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: _surface,
      elevation: 0.8,
      shadowColor: AppColors.abyssalBlue.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.all(17),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: _border.withValues(alpha: 0.70)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 37,
                    height: 37,
                    decoration: BoxDecoration(
                      color: AppColors.palladian,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.design_services_outlined,
                      size: 20,
                      color: AppColors.truffleTrouble,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      service.name,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                        color: _text,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 9),
              Text(
                service.sectorName,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppColors.truffleTrouble,
                ),
              ),
              if (service.shortDescription.trim().isNotEmpty) ...[
                const SizedBox(height: 9),
                Text(
                  service.shortDescription,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: _muted, height: 1.6),
                ),
              ],
              const SizedBox(height: 14),
              const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'عرض التفاصيل',
                    style: TextStyle(
                      color: AppColors.truffleTrouble,
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                    ),
                  ),
                  SizedBox(width: 5),
                  Icon(
                    Icons.arrow_back_rounded,
                    color: AppColors.truffleTrouble,
                    size: 17,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PageHeader extends StatelessWidget {
  const _PageHeader({
    required this.eyebrow,
    required this.title,
    required this.subtitle,
  });
  final String eyebrow;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return KhadamatBrandHero(
      eyebrow: eyebrow,
      title: title,
      subtitle: subtitle,
    );
  }
}

class _CatalogError extends StatelessWidget {
  const _CatalogError({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _surface,
        border: Border.all(color: _border),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: [
          const Text(
            'تعذر تحميل المحتوى',
            style: TextStyle(
              color: _text,
              fontSize: 17,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(color: _muted, height: 1.5),
          ),
          const SizedBox(height: 14),
          OutlinedButton(
            onPressed: onRetry,
            child: const Text('إعادة المحاولة'),
          ),
        ],
      ),
    );
  }
}

class _LoadingSection extends StatelessWidget {
  const _LoadingSection();
  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 48),
      child: Center(child: CircularProgressIndicator(color: AppColors.gold)),
    );
  }
}

class _EmptySection extends StatelessWidget {
  const _EmptySection({required this.message});
  final String message;
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(26),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Text(
        message,
        textAlign: TextAlign.center,
        style: const TextStyle(color: _muted, fontSize: 15),
      ),
    );
  }
}
