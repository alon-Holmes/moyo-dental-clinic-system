import 'package:intl/intl.dart';

class AppFormatters {
  AppFormatters._();

  static final NumberFormat _inrFormat = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 2,
  );

  static final NumberFormat _inrCompact = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 0,
  );

  static String inr(num amount, {bool showDecimals = true}) {
    return showDecimals ? _inrFormat.format(amount) : _inrCompact.format(amount);
  }

  static String dateLong(DateTime dt) => DateFormat('d MMMM EEEE').format(dt);
  static String dateMedium(DateTime dt) => DateFormat('dd MMM yyyy').format(dt);
  static String dateIso(DateTime dt) => DateFormat('yyyy-MM-dd').format(dt);
  static String time12h(DateTime dt) => DateFormat('hh:mm a').format(dt);

  static String formatTimeString(String hhmm) {
    final parts = hhmm.split(':');
    if (parts.length < 2) return hhmm;
    final h = int.tryParse(parts[0]) ?? 9;
    final m = int.tryParse(parts[1]) ?? 0;
    final dt = DateTime(2026, 1, 1, h, m);
    return DateFormat('hh:mm a').format(dt);
  }
}

class GstCalculation {
  final double subtotal;
  final double discount;
  final double taxableAmount;
  final double cgst;
  final double sgst;
  final double igst;
  final double totalTax;
  final double grandTotal;

  const GstCalculation({
    required this.subtotal,
    required this.discount,
    required this.taxableAmount,
    required this.cgst,
    required this.sgst,
    required this.igst,
    required this.totalTax,
    required this.grandTotal,
  });

  static GstCalculation compute({
    required List<({int quantity, double unitPrice, double taxRate})> lines,
    double discountAmount = 0,
    bool isGstEnabled = true,
    bool isInterState = false,
  }) {
    double subtotal = 0;
    double weightedTaxBase = 0;
    double rawTaxSum = 0;

    for (final line in lines) {
      final lineBase = (line.quantity * line.unitPrice);
      subtotal += lineBase;
      if (isGstEnabled && line.taxRate > 0) {
        weightedTaxBase += lineBase;
        rawTaxSum += lineBase * (line.taxRate / 100.0);
      }
    }

    final clampedDiscount = discountAmount.clamp(0.0, subtotal).toDouble();
    final taxableAmount = (subtotal - clampedDiscount).clamp(0.0, double.infinity).toDouble();

    // Scale tax proportionally if an invoice-level discount is applied
    final discountRatio = subtotal > 0 ? (taxableAmount / subtotal) : 1.0;
    final totalTax = isGstEnabled ? _round2(rawTaxSum * discountRatio) : 0.0;

    double cgst = 0;
    double sgst = 0;
    double igst = 0;
    if (totalTax > 0) {
      if (isInterState) {
        igst = totalTax;
      } else {
        cgst = _round2(totalTax / 2.0);
        sgst = _round2(totalTax - cgst);
      }
    }

    final _ = weightedTaxBase;
    final grandTotal = _round2(taxableAmount + totalTax);

    return GstCalculation(
      subtotal: _round2(subtotal),
      discount: _round2(clampedDiscount),
      taxableAmount: _round2(taxableAmount),
      cgst: cgst,
      sgst: sgst,
      igst: igst,
      totalTax: totalTax,
      grandTotal: grandTotal,
    );
  }

  static double _round2(double v) => (v * 100).roundToDouble() / 100.0;
}
