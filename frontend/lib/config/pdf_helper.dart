import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../models/order_model.dart';
import '../services/ai_service.dart';
import 'format_utils.dart';

class PdfHelper {
  static Future<void> exportTimelinePdf({
    required AiTimelineResponse timeline,
    required String packageName,
    required int guestCount,
  }) async {
    final doc = pw.Document();
    final font = await PdfGoogleFonts.beVietnamProRegular();
    final bold = await PdfGoogleFonts.beVietnamProBold();

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        theme: pw.ThemeData.withFont(base: font, bold: bold),
        build: (context) => [
          pw.Text(
            'EVENTIFY AI — KỊCH BẢN SỰ KIỆN',
            style: pw.TextStyle(fontSize: 12, color: PdfColors.amber800, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 4),
          pw.Text(timeline.title, style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 6),
          pw.Text('Gói: $packageName  |  Quy mô: $guestCount khách'),
          pw.Divider(height: 20),
          pw.Text('Lịch trình chi tiết:', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 8),
          ...timeline.slots.map(
            (s) => pw.Container(
              margin: const pw.EdgeInsets.only(bottom: 8),
              padding: const pw.EdgeInsets.all(10),
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: PdfColors.grey300),
                borderRadius: pw.BorderRadius.circular(6),
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text('${s.time} — ${s.title}', style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
                  pw.SizedBox(height: 3),
                  pw.Text(s.description, style: const pw.TextStyle(fontSize: 11)),
                ],
              ),
            ),
          ),
          if (timeline.checklistPrep.isNotEmpty) ...[
            pw.SizedBox(height: 14),
            pw.Text('Danh sách việc cần chuẩn bị:', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
            pw.SizedBox(height: 6),
            ...timeline.checklistPrep.map(
              (item) => pw.Padding(
                padding: const pw.EdgeInsets.only(bottom: 4),
                child: pw.Text('• $item', style: const pw.TextStyle(fontSize: 11)),
              ),
            ),
          ],
        ],
      ),
    );

    await Printing.layoutPdf(onLayout: (format) async => doc.save());
  }

  static Future<void> exportOrderReceiptPdf(OrderModel order) async {
    final doc = pw.Document();
    final font = await PdfGoogleFonts.beVietnamProRegular();
    final bold = await PdfGoogleFonts.beVietnamProBold();

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        theme: pw.ThemeData.withFont(base: font, bold: bold),
        build: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text('EVENTIFY AI', style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold)),
            pw.Text('BIÊN LAI XÁC NHẬN THANH TOÁN DỊCH VỤ SỰ KIỆN'),
            pw.Divider(height: 24),
            pw.Text('Mã đơn hàng: #${order.orderCode}'),
            pw.Text('Gói dịch vụ: ${order.packageName ?? 'Tùy chỉnh'}'),
            pw.Text('Ngày tổ chức: ${FormatUtils.dateVi(order.eventDate)} lúc ${order.eventTime}'),
            pw.Text('Địa điểm: ${order.eventLocation}'),
            pw.Text('Số khách: ${order.guestCount} khách'),
            pw.SizedBox(height: 16),
            pw.Text('Chi tiết thanh toán:', style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
            pw.SizedBox(height: 6),
            pw.Text('Tổng giá trị đơn: ${FormatUtils.currency(order.totalAmount)}'),
            if (order.discountAmount > 0)
              pw.Text('Giảm giá (${order.voucherCode ?? ''}): -${FormatUtils.currency(order.discountAmount)}'),
            pw.Text('Đã thanh toán: ${FormatUtils.currency(order.paidAmount)}'),
            pw.Text('Còn lại: ${FormatUtils.currency(order.remainingAmount)}'),
            pw.SizedBox(height: 10),
            pw.Text(
              'Trạng thái: ${order.status == 'completed' ? 'ĐÃ TẤT TOÁN 100%' : order.status.toUpperCase()}',
              style: pw.TextStyle(fontWeight: pw.FontWeight.bold, color: PdfColors.green800),
            ),
            pw.Divider(height: 30),
            pw.Text('Cảm ơn quý khách đã tin tưởng Eventify AI!', style: const pw.TextStyle(fontSize: 11)),
          ],
        ),
      ),
    );

    await Printing.layoutPdf(onLayout: (format) async => doc.save());
  }
}
