import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Branded hero using the project's approved solid-color palette.
/// The square icon is a temporary in-app brand mark, not an official logo file.
class KhadamatBrandHero extends StatelessWidget {
  const KhadamatBrandHero({
    super.key,
    required this.eyebrow,
    required this.title,
    required this.subtitle,
  });

  final String eyebrow;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(26),
      child: ColoredBox(
        color: AppColors.blueFantastic,
        child: Stack(
          clipBehavior: Clip.hardEdge,
          children: [
            Positioned(
              left: -65,
              top: -55,
              child: Container(
                width: 205,
                height: 205,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    width: 1.5,
                    color: AppColors.champagne.withValues(alpha: 0.30),
                  ),
                ),
              ),
            ),
            Positioned(
              left: 8,
              top: 8,
              child: Container(
                width: 108,
                height: 108,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: AppColors.champagne.withValues(alpha: 0.15),
                  ),
                ),
              ),
            ),
            Positioned(
              left: 28,
              bottom: -34,
              child: Transform.rotate(
                angle: 0.55,
                child: Container(
                  width: 90,
                  height: 90,
                  decoration: BoxDecoration(
                    border: Border.all(
                      color: AppColors.champagne.withValues(alpha: 0.20),
                    ),
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 22, 22, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: AppColors.abyssalBlue,
                          borderRadius: BorderRadius.circular(13),
                          border: Border.all(
                            color: AppColors.champagne.withValues(alpha: 0.65),
                          ),
                        ),
                        child: const Icon(
                          Icons.widgets_rounded,
                          color: AppColors.champagne,
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'خدمات',
                            style: TextStyle(
                              color: AppColors.softWhite,
                              fontWeight: FontWeight.w800,
                              fontSize: 17,
                            ),
                          ),
                          Text(
                            eyebrow,
                            textDirection: TextDirection.ltr,
                            style: const TextStyle(
                              color: AppColors.champagne,
                              fontSize: 10,
                              letterSpacing: 1,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 29),
                  Text(
                    title,
                    style: const TextStyle(
                      color: AppColors.softWhite,
                      fontSize: 27,
                      height: 1.3,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      color: AppColors.palladian,
                      fontSize: 13.5,
                      height: 1.7,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.abyssalBlue,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: AppColors.champagne.withValues(alpha: 0.38),
                      ),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.auto_awesome_rounded,
                          color: AppColors.champagne,
                          size: 15,
                        ),
                        SizedBox(width: 7),
                        Text(
                          'حلول تناسب احتياجك',
                          style: TextStyle(
                            color: AppColors.softWhite,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
