import 'package:intl/intl.dart';

class FormatUtils {
  static final NumberFormat _vndFormat = NumberFormat.currency(
    locale: 'vi_VN',
    symbol: '₫',
    decimalDigits: 0,
  );

  static String currency(num value) => _vndFormat.format(value);

  /// Viết hoa chữ cái đầu mỗi từ ("phạm ngọc hân" -> "Phạm Ngọc Hân")
  static String capitalizeWords(String? input) {
    if (input == null || input.trim().isEmpty) return '';
    return input
        .trim()
        .split(RegExp(r'\s+'))
        .map((word) {
          if (word.isEmpty) return word;
          return word[0].toUpperCase() + word.substring(1).toLowerCase();
        })
        .join(' ');
  }

  /// Lấy tên gọi cuối cùng đã viết hoa ("phạm ngọc hân" -> "Hân")
  static String firstName(String? fullName) {
    final clean = capitalizeWords(fullName);
    if (clean.isEmpty) return 'bạn';
    return clean.split(' ').last;
  }

  /// Chuyển yyyy-MM-dd sang dd/MM/yyyy
  static String dateVi(String? isoDate) {
    if (isoDate == null || isoDate.isEmpty) return '';
    final dt = DateTime.tryParse(isoDate);
    if (dt == null) return isoDate;
    return DateFormat('dd/MM/yyyy').format(dt);
  }
}
