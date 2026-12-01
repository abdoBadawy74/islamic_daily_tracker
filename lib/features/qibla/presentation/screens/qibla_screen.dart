import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_compass/flutter_compass.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:islamic_daily_tracker/core/services/prayer_time_service.dart';
import 'package:islamic_daily_tracker/core/theme/app_colors.dart';
import 'package:islamic_daily_tracker/core/widgets/app_card.dart';
import 'package:islamic_daily_tracker/data/models/app_settings.dart';
import 'package:islamic_daily_tracker/features/home/providers/home_providers.dart';

class QiblaScreen extends ConsumerWidget {
  const QiblaScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(appSettingsProvider).value ?? const AppSettings();
    final qiblaAngle = PrayerTimeService.getQiblaDirection(
      settings.latitude,
      settings.longitude,
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('اتجاه القبلة'),
        actions: [
          IconButton(
            icon: const Icon(Icons.my_location_rounded),
            tooltip: 'تحديث الموقع (GPS)',
            onPressed: () async {
              final ok =
                  await ref.read(homeActionsProvider).refreshAutoLocation();
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    ok
                        ? 'تم تحديث الموقع وحساب القبلة بدقة'
                        : 'تعذر الوصول للموقع، يمكنك اختيار المدينة من الإعدادات',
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
          final relativeAngle =
              hasCompass ? (qiblaAngle - heading) : qiblaAngle;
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
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 12),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.location_on_outlined,
                                color: AppColors.primary, size: 20),
                            const SizedBox(width: 6),
                            Text(
                              settings.locationName,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(10),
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
                        color:
                            isAligned ? AppColors.emerald : AppColors.gold,
                        width: isAligned ? 4 : 3,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: (isAligned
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
                                      color: AppColors.error
                                          .withValues(alpha: 0.85),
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
                                padding: const EdgeInsets.all(6),
                                decoration: BoxDecoration(
                                  color: isAligned
                                      ? AppColors.emerald
                                      : AppColors.primaryDark,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.navigation_rounded,
                                  color: Colors.white,
                                  size: 34,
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
                            border: Border.all(
                              color: AppColors.gold,
                              width: 2,
                            ),
                          ),
                          child: const Icon(
                            Icons.mosque_rounded,
                            color: AppColors.primaryDark,
                            size: 22,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),

                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 18, vertical: 10),
                    decoration: BoxDecoration(
                      color: isAligned
                          ? AppColors.emerald.withValues(alpha: 0.12)
                          : AppColors.beigeLight,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: isAligned
                            ? AppColors.emerald
                            : AppColors.beigeDark,
                      ),
                    ),
                    child: Text(
                      !hasCompass
                          ? 'مستشعر البوصلة غير متاح على هذا الجهاز — اتجاه الكعبة ${qiblaAngle.toStringAsFixed(1)}° من الشمال'
                          : isAligned
                              ? '✨ أنت تواجه القبلة المشرفة الآن'
                              : 'وجّه الهاتف حتى يشير السهم للأعلى نحو الكعبة',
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
          );
        },
      ),
    );
  }
}
