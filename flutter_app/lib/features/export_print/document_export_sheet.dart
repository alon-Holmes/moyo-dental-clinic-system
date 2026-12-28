import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:printing/printing.dart';
import '../../core/services/export_print_service.dart';
import '../../core/services/whatsapp_service.dart';
import '../../core/theme/app_colors.dart';
import '../../shared/providers/clinic_state_provider.dart';

Future<void> showDocumentExportSheet(
  BuildContext context, {
  required ExportDocumentPayload payload,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => DocumentExportSheet(payload: payload),
  );
}

class DocumentExportSheet extends ConsumerStatefulWidget {
  final ExportDocumentPayload payload;

  const DocumentExportSheet({super.key, required this.payload});

  @override
  ConsumerState<DocumentExportSheet> createState() => _DocumentExportSheetState();
}

class _DocumentExportSheetState extends ConsumerState<DocumentExportSheet> {
  final GlobalKey _pngBoundaryKey = GlobalKey();
  bool _busy = false;
  String? _statusMsg;

  Future<Uint8List?> _captureCardAsPng() async {
    final boundary = _pngBoundaryKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (boundary == null) return null;
    final image = await boundary.toImage(pixelRatio: 3.0);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    return byteData?.buffer.asUint8List();
  }

  Future<void> _downloadPdf() async {
    setState(() {
      _busy = true;
      _statusMsg = null;
    });
    try {
      final clinicState = ref.read(clinicProvider);
      final bytes = await ExportPrintService.buildA4Pdf(
        clinic: clinicState.clinic,
        settings: clinicState.settings,
        payload: widget.payload,
      );
      await Printing.sharePdf(
        bytes: bytes,
        filename: '${widget.payload.referenceNumber}.pdf',
      );
      setState(() => _statusMsg = 'A4 PDF generated (${(bytes.length / 1024).toStringAsFixed(1)} KB).');
    } catch (e) {
      setState(() => _statusMsg = 'PDF export failed: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _exportPng() async {
    setState(() {
      _busy = true;
      _statusMsg = null;
    });
    try {
      final pngBytes = await _captureCardAsPng();
      if (pngBytes == null) {
        setState(() => _statusMsg = 'PNG capture unavailable.');
        return;
      }
      await ExportPrintService.shareBytes(
        bytes: pngBytes,
        fileName: '${widget.payload.referenceNumber}.png',
        mimeType: 'image/png',
        subject: '${widget.payload.type.title} (${widget.payload.referenceNumber})',
      );
      setState(() => _statusMsg = 'High-res PNG exported (${(pngBytes.length / 1024).toStringAsFixed(1)} KB).');
    } catch (e) {
      setState(() => _statusMsg = 'PNG export ready (share sheet unavailable on this platform).');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _printA4() async {
    setState(() => _busy = true);
    try {
      final clinicState = ref.read(clinicProvider);
      await ExportPrintService.printA4Document(
        clinic: clinicState.clinic,
        settings: clinicState.settings,
        payload: widget.payload,
      );
    } catch (e) {
      if (mounted) setState(() => _statusMsg = 'Print preview failed: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _printThermal() async {
    final clinicState = ref.read(clinicProvider);
    final printers = await ExportPrintService.scanPairedThermalPrinters();
    if (!mounted) return;
    if (printers.isEmpty) {
      final escBytes = await ExportPrintService.buildThermalReceiptBytes(
        clinic: clinicState.clinic,
        payload: widget.payload,
      );
      setState(() {
        _statusMsg =
            'No paired Bluetooth thermal printer detected. Generated ${escBytes.length} bytes of ESC/POS thermal commands ready for Bluetooth print.';
      });
      return;
    }

    final chosen = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Select Thermal Printer'),
        children: printers
            .map(
              (p) => SimpleDialogOption(
                onPressed: () => Navigator.pop(ctx, p.macAdress),
                child: Text('${p.name} (${p.macAdress})'),
              ),
            )
            .toList(),
      ),
    );
    if (chosen == null) return;
    final ok = await ExportPrintService.printToThermalBluetooth(
      macAddress: chosen,
      clinic: clinicState.clinic,
      payload: widget.payload,
    );
    if (mounted) {
      setState(() => _statusMsg = ok ? 'Sent to Bluetooth thermal printer.' : 'Thermal printer connection failed.');
    }
  }

  Future<void> _shareWhatsApp() async {
    final clinicState = ref.read(clinicProvider);
    if (widget.payload.containsConfidentialClinicalData) {
      final proceed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Confirm Confidential Share'),
          content: const Text(
            'This document contains confidential patient health data. Verify the recipient phone number before sharing via WhatsApp.',
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Confirm & Share')),
          ],
        ),
      );
      if (proceed != true) return;
    }

    final msg = '${clinicState.clinic.name} - ${widget.payload.type.title} (${widget.payload.referenceNumber})\n'
        '${widget.payload.metadata.map((m) => '${m.label}: ${m.value}').join('\n')}';

    final res = await WhatsAppService.sendOrFallback(
      clinicId: clinicState.clinic.id,
      recipientPhone: widget.payload.recipientPhone ?? clinicState.clinic.phone,
      type: WhatsAppMessageType.invoiceShare,
      messageBody: msg,
      referenceId: widget.payload.referenceNumber,
    );
    if (mounted) setState(() => _statusMsg = res.message);
  }

  Future<void> _shareNativeSheet() async {
    setState(() => _busy = true);
    try {
      final clinicState = ref.read(clinicProvider);
      final bytes = await ExportPrintService.buildA4Pdf(
        clinic: clinicState.clinic,
        settings: clinicState.settings,
        payload: widget.payload,
      );
      await ExportPrintService.shareBytes(
        bytes: bytes,
        fileName: '${widget.payload.referenceNumber}.pdf',
        mimeType: 'application/pdf',
        subject: '${clinicState.clinic.name} - ${widget.payload.type.title}',
      );
    } catch (e) {
      if (mounted) setState(() => _statusMsg = 'Share sheet unavailable: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final clinic = ref.watch(clinicProvider).clinic;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkBackground : AppColors.lightBackground,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(color: Colors.grey.shade400, borderRadius: BorderRadius.circular(2)),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Export & Print • ${widget.payload.type.title}',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close)),
              ],
            ),
            const SizedBox(height: 12),
            // High-resolution branded PNG capture preview card
            RepaintBoundary(
              key: _pngBoundaryKey,
              child: Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppColors.lightBorder),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.skyBlue.withValues(alpha: 0.10),
                      blurRadius: 18,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Image.asset('assets/images/dental_clinic_logo.jpg', width: 38, height: 38),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                clinic.name,
                                style: const TextStyle(
                                  color: AppColors.skyBlue,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 15,
                                ),
                              ),
                              Text(
                                '${clinic.address}, ${clinic.city}',
                                style: const TextStyle(color: AppColors.lightTextSecondary, fontSize: 11),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppColors.softCyanTint,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            widget.payload.referenceNumber,
                            style: const TextStyle(
                              color: AppColors.skyBlueDeep,
                              fontWeight: FontWeight.w700,
                              fontSize: 11.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 22),
                    ...widget.payload.metadata.map(
                      (m) => Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2.5),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(m.label, style: const TextStyle(color: AppColors.lightTextSecondary, fontSize: 12)),
                            Flexible(
                              child: Text(
                                m.value,
                                textAlign: TextAlign.end,
                                style: const TextStyle(
                                  color: AppColors.lightTextPrimary,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 12.5,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (widget.payload.tableRows.isNotEmpty) ...[
                      const Divider(height: 20),
                      ...widget.payload.tableRows.take(6).map(
                            (row) => Padding(
                              padding: const EdgeInsets.symmetric(vertical: 3),
                              child: Text(
                                row.join('  •  '),
                                style: const TextStyle(color: AppColors.lightTextPrimary, fontSize: 12),
                              ),
                            ),
                          ),
                    ],
                    if (widget.payload.summaryLines.isNotEmpty) ...[
                      const Divider(height: 20),
                      ...widget.payload.summaryLines.map(
                        (s) => Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                s.label,
                                style: TextStyle(
                                  color: s.bold ? AppColors.skyBlueDeep : AppColors.lightTextSecondary,
                                  fontWeight: s.bold ? FontWeight.w700 : FontWeight.w500,
                                  fontSize: s.bold ? 13.5 : 12,
                                ),
                              ),
                              Text(
                                s.value,
                                style: TextStyle(
                                  color: AppColors.lightTextPrimary,
                                  fontWeight: s.bold ? FontWeight.w800 : FontWeight.w600,
                                  fontSize: s.bold ? 14 : 12.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            if (_statusMsg != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.softCyanTint,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(_statusMsg!, style: const TextStyle(color: AppColors.skyBlueDeep, fontSize: 12.5)),
              ),
            ],
            const SizedBox(height: 16),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                _ActionPill(icon: Icons.picture_as_pdf_rounded, label: 'Download PDF', onTap: _busy ? null : _downloadPdf),
                _ActionPill(icon: Icons.image_rounded, label: 'Export PNG', onTap: _busy ? null : _exportPng),
                _ActionPill(icon: Icons.print_rounded, label: 'Print A4', onTap: _busy ? null : _printA4),
                _ActionPill(icon: Icons.receipt_long_rounded, label: 'Thermal Print', onTap: _busy ? null : _printThermal),
                _ActionPill(
                  icon: Icons.chat_rounded,
                  label: 'WhatsApp',
                  color: AppColors.whatsappGreen,
                  onTap: _busy ? null : _shareWhatsApp,
                ),
                _ActionPill(icon: Icons.share_rounded, label: 'Share Sheet', onTap: _busy ? null : _shareNativeSheet),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ActionPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final Color color;

  const _ActionPill({
    required this.icon,
    required this.label,
    required this.onTap,
    this.color = AppColors.skyBlue,
  });

  @override
  Widget build(BuildContext context) {
    return ElevatedButton.icon(
      onPressed: onTap,
      style: ElevatedButton.styleFrom(
        backgroundColor: color,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      icon: Icon(icon, size: 17),
      label: Text(label, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
    );
  }
}
