import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_compass/flutter_compass.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:islamic_daily_tracker/core/services/prayer_time_service.dart';
import 'package:islamic_daily_tracker/core/theme/app_colors.dart';
import 'package:islamic_daily_tracker/core/widgets/app_card.dart';
import 'package:islamic_daily_tracker/data/models/app_settings.dart';
import 'package:islamic_daily_tracker/features/home/providers/home_providers.dart';

class QiblaScreen extends ConsumerWidget {
  const QiblaScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings =
        ref.watch(appSettingsProvider).value ?? const AppSettings();
    final qiblaAngle = PrayerTimeService.getQiblaDirection(
      settings.latitude,
      settings.longitude,
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('اتجاه القبلة'),
        actions: [
          IconButton(
            key: const ValueKey('qibla_refresh_location'),
            icon: const FaIcon(FontAwesomeIcons.locationCrosshairs, size: 18),
            tooltip: 'تحديث الموقع (GPS)',
            onPressed: () async {
              final ok = await ref
                  .read(homeActionsProvider)
                  .refreshAutoLocation();
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    ok ? 'تم تحديث الموقع وحساب القبلة بدقة' : 'تعذر الوصول للموقع، يمكنك اختيار المدينة من الإعدادات',
                  ),
                ),
              );
            },
          ),
        ],
      ),
      body: StreamBuilder<CompassEvent>(
        stream: FlutterCompass.events,
        builder: (context, snapshot) {
          final heading = snapshot.data?.heading;
          final hasCompass = heading != null;
          final relativeAngle = hasCompass
              ? (qiblaAngle - heading)
              : qiblaAngle;
          final normalizedDiff = ((relativeAngle + 540) % 360) - 180;
          final isAligned = hasCompass && normalizedDiff.abs() <= 5;

          return Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  AppCard(
                    margin: EdgeInsets.zero,
                    padding: const EdgeInsets.all(16),
                    child: Wrap(
                      spacing: 12,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      alignment: WrapAlignment.spaceBetween,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const FaIcon(
                              FontAwesomeIcons.locationDot,
                              color: AppColors.primary,
                              size: 16,
                            ),
                            const SizedBox(width: 8),
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 220),
                              child: Text(
                                settings.locationName,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                          ],
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            'زاوية القبلة: ${qiblaAngle.toStringAsFixed(1)}°',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: AppColors.primaryDark,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 28),

                  // Compass Circle
                  Container(
                    width: 270,
                    height: 270,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.cardBg,
                      border: Border.all(
                        color: isAligned ? AppColors.emerald : AppColors.gold,
                        width: isAligned ? 4 : 3,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color:
                              (isAligned
                                      ? AppColors.emerald
                                      : AppColors.primaryDark)
                                  .withValues(alpha: 0.16),
                          blurRadius: 20,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        // Outer North Ring
                        Transform.rotate(
                          angle: -(heading ?? 0) * math.pi / 180,
                          child: SizedBox(
                            width: 245,
                            height: 245,
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                Positioned(
                                  top: 8,
                                  child: Text(
                                    'شمال',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.error.withValues(
                                        alpha: 0.85,
                                      ),
                                    ),
                                  ),
                                ),
                                const Positioned(
                                  bottom: 8,
                                  child: Text(
                                    'جنوب',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: AppColors.textLight,
                                    ),
                                  ),
                                ),
                                const Positioned(
                                  right: 10,
                                  child: Text(
                                    'شرق',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: AppColors.textLight,
                                    ),
                                  ),
                                ),
                                const Positioned(
                                  left: 10,
                                  child: Text(
                                    'غرب',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: AppColors.textLight,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),

                        // Qibla Pointer
                        Transform.rotate(
                          angle: relativeAngle * math.pi / 180,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                decoration: BoxDecoration(
                                  color: isAligned
                                      ? AppColors.emerald
                                      : AppColors.primaryDark,
                                  shape: BoxShape.circle,
                                ),
                                width: 48,
                                height: 48,
                                alignment: Alignment.center,
                                child: const FaIcon(
                                  FontAwesomeIcons.kaaba,
                                  color: Colors.white,
                                  size: 22,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Container(
                                width: 4,
                                height: 70,
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      isAligned
                                          ? AppColors.emerald
                                          : AppColors.goldDark,
                                      Colors.transparent,
                                    ],
                                  ),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ),
                              const SizedBox(height: 36),
                            ],
                          ),
                        ),

                        // Center Kaaba Badge
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            shape: BoxShape.circle,
                            border: Border.all(color: AppColors.gold, width: 2),
                          ),
                          alignment: Alignment.center,
                          child: const FaIcon(
                            FontAwesomeIcons.solidCompass,
                            color: AppColors.primaryDark,
                            size: 20,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),

                  AnimatedContainer(
                    key: const ValueKey('qibla_status'),
                    duration: const Duration(milliseconds: 200),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: isAligned
                          ? AppColors.emerald.withValues(alpha: 0.12)
                          : AppColors.beigeLight,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isAligned
                            ? AppColors.emerald
                            : AppColors.beigeDark,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        FaIcon(
                          !hasCompass
                              ? FontAwesomeIcons.circleInfo
                              : isAligned
                              ? FontAwesomeIcons.solidCircleCheck
                              : FontAwesomeIcons.solidCompass,
                          size: 16,
                          color: isAligned
                              ? AppColors.emerald
                              : AppColors.primary,
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            !hasCompass
                                ? 'مستشعر البوصلة غير متاح على هذا الجهاز — اتجاه الكعبة ${qiblaAngle.toStringAsFixed(1)}° من الشمال'
                                : isAligned
                                ? 'أنت تواجه القبلة المشرفة الآن'
                                : 'وجّه الهاتف حتى تصبح الكعبة في الأعلى',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: isAligned
                                  ? AppColors.emerald
                                  : AppColors.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
