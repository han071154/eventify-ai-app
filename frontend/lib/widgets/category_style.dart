import 'package:flutter/material.dart';
import '../config/app_theme.dart';

class CategoryStyle {
  final IconData icon;
  final Color accent;
  final Color pastel;

  const CategoryStyle({
    required this.icon,
    required this.accent,
    required this.pastel,
  });

  static CategoryStyle forCategory(String category) {
    final lower = category.trim().toLowerCase();
    if (lower.contains('cưới') || lower.contains('kỷ niệm')) {
      return const CategoryStyle(
        icon: Icons.favorite,
        accent: Color(0xFFE11D48), // Hồng Rose
        pastel: Color(0xFFFFF1F2),
      );
    }
    if (lower.contains('sinh nhật')) {
      return const CategoryStyle(
        icon: Icons.cake,
        accent: Color(0xFFEA580C), // Cam San Hô
        pastel: Color(0xFFFFF7ED),
      );
    }
    if (lower.contains('doanh nghiệp') || lower.contains('gala') || lower.contains('party')) {
      return const CategoryStyle(
        icon: Icons.celebration,
        accent: Color(0xFF7C3AED), // Tím Hoàng Gia
        pastel: Color(0xFFF5F3FF),
      );
    }
    if (lower.contains('hội thảo') || lower.contains('hội nghị') || lower.contains('workshop')) {
      return const CategoryStyle(
        icon: Icons.mic,
        accent: Color(0xFF2563EB), // Xanh Cobalt
        pastel: Color(0xFFEFF6FF),
      );
    }
    return const CategoryStyle(
      icon: Icons.auto_awesome,
      accent: AppTheme.champagneGold, // Vàng Champagne
      pastel: Color(0xFFFEFCE8),
    );
  }
}
