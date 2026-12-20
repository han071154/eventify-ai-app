import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../config/app_theme.dart';
import '../config/format_utils.dart';
import '../models/event_package_model.dart';
import 'category_style.dart';

class PackageCard extends StatelessWidget {
  final EventPackageModel package;
  final VoidCallback onTap;
  final bool isCompared;
  final VoidCallback? onToggleCompare;

  const PackageCard({
    super.key,
    required this.package,
    required this.onTap,
    this.isCompared = false,
    this.onToggleCompare,
  });

  @override
  Widget build(BuildContext context) {
    final catStyle = CategoryStyle.forCategory(package.category);
    final isHot = package.rating >= 4.9;
    final hasPromo = package.basePrice >= 20000000;

    return Container(
      margin: const EdgeInsets.only(bottom: 18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.stoneBorder, width: 1),
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: 4 / 3,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  package.imageUrl != null && package.imageUrl!.isNotEmpty
                      ? CachedNetworkImage(
                          imageUrl: package.imageUrl!,
                          fit: BoxFit.cover,
                          placeholder: (_, __) => Container(
                            color: const Color(0xFFF5F5F4),
                            child: const Center(
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                          ),
                          errorWidget: (_, __, ___) => _placeholderImage(),
                        )
                      : _placeholderImage(),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        stops: const [0.35, 1.0],
                        colors: [
                          Colors.transparent,
                          Colors.black.withValues(alpha: 0.85),
                        ],
                      ),
                    ),
                  ),
                  // Top-left: Category badge + Hot/Promo badge
                  Positioned(
                    top: 12,
                    left: 12,
                    right: 76,
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.50),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: catStyle.accent.withValues(alpha: 0.75),
                              width: 1,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(catStyle.icon, size: 12.5, color: catStyle.pastel),
                              const SizedBox(width: 4),
                              Text(
                                package.category.toUpperCase(),
                                style: const TextStyle(
                                  fontSize: 10,
                                  letterSpacing: 0.6,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (isHot || hasPromo)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF43F5E),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              isHot ? '🔥 Hot' : '-10%',
                              style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  // Glassmorphism rating badge (top-right)
                  Positioned(
                    top: 12,
                    right: 12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.22),
                          width: 1,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.star, color: AppTheme.champagneBright, size: 14),
                          const SizedBox(width: 4),
                          Text(
                            package.rating.toStringAsFixed(1),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  // Editorial Serif Title + Champagne Gold Price
                  Positioned(
                    bottom: 14,
                    left: 16,
                    right: 16,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          package.name,
                          style: AppTheme.serifTitle(
                            fontSize: 20,
                            color: Colors.white,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Text(
                              FormatUtils.currency(package.basePrice),
                              style: const TextStyle(
                                color: AppTheme.champagneBright,
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                '• ${package.guestRange}',
                                style: const TextStyle(color: Colors.white70, fontSize: 12.5),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      package.description,
                      style: const TextStyle(fontSize: 12.5, color: AppTheme.warmGray),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (onToggleCompare != null) ...[
                    const SizedBox(width: 10),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        backgroundColor: isCompared ? catStyle.pastel : Colors.transparent,
                        side: BorderSide(
                          color: isCompared ? catStyle.accent : AppTheme.stoneBorder,
                          width: isCompared ? 1.3 : 1,
                        ),
                      ),
                      onPressed: onToggleCompare,
                      icon: Icon(
                        isCompared ? Icons.check_circle : Icons.compare_arrows,
                        size: 15,
                        color: isCompared ? catStyle.accent : AppTheme.charcoal,
                      ),
                      label: Text(
                        isCompared ? 'Đã chọn' : 'So sánh',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: isCompared ? catStyle.accent : AppTheme.charcoal,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _placeholderImage() {
    return Container(
      color: const Color(0xFFE7E5E4),
      child: const Center(
        child: Icon(Icons.celebration_outlined, size: 48, color: AppTheme.mutedIcon),
      ),
    );
  }
}
