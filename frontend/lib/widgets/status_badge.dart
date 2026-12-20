import 'package:flutter/material.dart';

class StatusBadge extends StatelessWidget {
  final String status;

  const StatusBadge({super.key, required this.status});

  @override
  Widget build(BuildContext context) {
    final (label, bg, fg) = switch (status) {
      'pending_deposit' || 'pending' => (
          'Chờ cọc',
          const Color(0xFFFEF3C7),
          const Color(0xFFD97706),
        ),
      'deposited' || 'paid' || 'confirmed' => (
          'Đã cọc 30%',
          const Color(0xFFDBEAFE),
          const Color(0xFF2563EB),
        ),
      'in_progress' => (
          'Đang Setup',
          const Color(0xFFEDE9FE),
          const Color(0xFF7C3AED),
        ),
      'waiting_final_payment' => (
          'Chờ tất toán 70%',
          const Color(0xFFFFEDD5),
          const Color(0xFFC2410C),
        ),
      'completed' => (
          'Hoàn thành',
          const Color(0xFFDCFCE7),
          const Color(0xFF16A34A),
        ),
      'cancelled' => (
          'Đã hủy',
          const Color(0xFFFEE2E2),
          const Color(0xFFDC2626),
        ),
      _ => (
          'Chờ cọc',
          const Color(0xFFFEF3C7),
          const Color(0xFFD97706),
        ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: fg,
          fontWeight: FontWeight.w700,
          fontSize: 11.5,
        ),
      ),
    );
  }
}
