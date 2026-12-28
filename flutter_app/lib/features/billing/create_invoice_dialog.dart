import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../shared/models/models.dart';
import '../../shared/providers/clinic_state_provider.dart';

Future<Invoice?> showCreateInvoiceDialog(
  BuildContext context, {
  String? preselectedPatientId,
  String? appointmentId,
}) {
  return showDialog<Invoice>(
    context: context,
    builder: (_) => _CreateInvoiceDialog(
      preselectedPatientId: preselectedPatientId,
      appointmentId: appointmentId,
    ),
  );
}

class _CreateInvoiceDialog extends ConsumerStatefulWidget {
  final String? preselectedPatientId;
  final String? appointmentId;

  const _CreateInvoiceDialog({this.preselectedPatientId, this.appointmentId});

  @override
  ConsumerState<_CreateInvoiceDialog> createState() => _CreateInvoiceDialogState();
}

class _CreateInvoiceDialogState extends ConsumerState<_CreateInvoiceDialog> {
  String? _patientId;
  String? _selectedServiceId;
  int _qty = 1;
  bool _isGst = true;
  final _discountCtrl = TextEditingController(text: '0');
  final _notesCtrl = TextEditingController();
  final List<InvoiceItem> _items = [];

  @override
  void initState() {
    super.initState();
    final clinic = ref.read(clinicProvider);
    _patientId = widget.preselectedPatientId ?? clinic.patients.first.id;
    _selectedServiceId = clinic.services.first.id;
    _isGst = clinic.settings.gstEnabled;
  }

  @override
  void dispose() {
    _discountCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  void _addLineItem(DentalService srv) {
    setState(() {
      _items.add(
        InvoiceItem(
          description: srv.name,
          serviceId: srv.id,
          quantity: _qty,
          unitPrice: srv.price,
          taxRate: srv.taxRate > 0 ? srv.taxRate : (_isGst ? 18.0 : 0.0),
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final clinic = ref.watch(clinicProvider);
    final discount = double.tryParse(_discountCtrl.text.trim()) ?? 0.0;
    final calc = GstCalculation.compute(
      lines: _items.map((i) => (quantity: i.quantity, unitPrice: i.unitPrice, taxRate: i.taxRate)).toList(),
      discountAmount: discount,
      isGstEnabled: _isGst,
    );

    return AlertDialog(
      title: const Text('Generate INR ₹ Invoice'),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DropdownButtonFormField<String>(
                initialValue: _patientId,
                decoration: const InputDecoration(labelText: 'Patient'),
                items: clinic.patients
                    .map((p) => DropdownMenuItem(value: p.id, child: Text('${p.fullName} (${p.patientCode})')))
                    .toList(),
                onChanged: (v) => setState(() => _patientId = v),
              ),
              const SizedBox(height: 10),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('GST Tax Invoice'),
                subtitle: Text(_isGst ? 'Splits CGST + SGST in INR ₹' : 'Non-GST Bill'),
                value: _isGst,
                onChanged: (v) => setState(() => _isGst = v),
              ),
              Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: DropdownButtonFormField<String>(
                      initialValue: _selectedServiceId,
                      decoration: const InputDecoration(labelText: 'Treatment / Service'),
                      items: clinic.services
                          .where((s) => s.isActive)
                          .map((s) => DropdownMenuItem(
                                value: s.id,
                                child: Text('${s.name} (${AppFormatters.inr(s.price, showDecimals: false)})'),
                              ))
                          .toList(),
                      onChanged: (v) => setState(() => _selectedServiceId = v),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 68,
                    child: DropdownButtonFormField<int>(
                      initialValue: _qty,
                      decoration: const InputDecoration(labelText: 'Qty'),
                      items: [1, 2, 3, 4, 5]
                          .map((q) => DropdownMenuItem(value: q, child: Text('$q')))
                          .toList(),
                      onChanged: (v) => setState(() => _qty = v ?? 1),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () {
                  final srv = clinic.services.firstWhere((s) => s.id == _selectedServiceId);
                  _addLineItem(srv);
                },
                icon: const Icon(Icons.add),
                label: const Text('Add Item to Invoice'),
              ),
              const SizedBox(height: 10),
              ..._items.asMap().entries.map(
                    (e) => ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text('${e.value.description} x${e.value.quantity}'),
                      subtitle: Text('Tax: ${e.value.taxRate.toStringAsFixed(0)}%'),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(AppFormatters.inr(e.value.lineBase)),
                          IconButton(
                            icon: const Icon(Icons.delete_outline, size: 18, color: AppColors.danger),
                            onPressed: () => setState(() => _items.removeAt(e.key)),
                          ),
                        ],
                      ),
                    ),
                  ),
              const SizedBox(height: 8),
              TextField(
                controller: _discountCtrl,
                keyboardType: TextInputType.number,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(labelText: 'Discount (INR ₹)'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _notesCtrl,
                decoration: const InputDecoration(labelText: 'Billing Notes'),
              ),
              const Divider(height: 20),
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                const Text('Subtotal'),
                Text(AppFormatters.inr(calc.subtotal)),
              ]),
              if (_isGst) ...[
                Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  const Text('CGST + SGST'),
                  Text(AppFormatters.inr(calc.totalTax)),
                ]),
              ],
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                const Text('Grand Total', style: TextStyle(fontWeight: FontWeight.w800)),
                Text(AppFormatters.inr(calc.grandTotal), style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.skyBlue)),
              ]),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        ElevatedButton(
          onPressed: _items.isEmpty || _patientId == null
              ? null
              : () {
                  final inv = ref.read(clinicProvider.notifier).createInvoice(
                        patientId: _patientId!,
                        appointmentId: widget.appointmentId,
                        items: _items,
                        discountAmount: discount,
                        isGstInvoice: _isGst,
                        notes: _notesCtrl.text.trim(),
                      );
                  Navigator.pop(context, inv);
                },
          child: const Text('Issue Invoice'),
        ),
      ],
    );
  }
}
