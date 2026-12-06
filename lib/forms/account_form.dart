import 'package:flutter/material.dart';
import '../core/constants.dart';
import '../core/utils.dart';
import '../models/account.dart';
import '../services/app_state.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../widgets/common.dart';
import '../widgets/fields.dart';
import '../widgets/form_page.dart';

/// Crear o editar una cuenta (banco / billetera) con sus comisiones automáticas.
class AccountForm extends StatefulWidget {
  final AppState state;
  final Account? initial;
  const AccountForm({super.key, required this.state, this.initial});

  @override
  State<AccountForm> createState() => _AccountFormState();
}

class _AccountFormState extends State<AccountForm> {
  final formKey = GlobalKey<FormState>();
  Account? get a => widget.initial;

  late final name = TextEditingController(text: a?.name ?? '');
  late String cur = a?.cur ?? 'USD';
  late int color = a?.color ?? _nextColor();
  late final inPct = TextEditingController(text: _num(a?.feePct('in')));
  late final inFixed = TextEditingController(text: _num(a?.feeFixed('in')));
  late final outPct = TextEditingController(text: _num(a?.feePct('out')));
  late final outFixed = TextEditingController(text: _num(a?.feeFixed('out')));

  static String _num(double? v) =>
      v == null || v == 0 ? '' : (v == v.roundToDouble() ? v.round().toString() : v.toString());

  static double _parse(String s) => double.tryParse(s.replaceAll(',', '.').trim()) ?? 0;

  int _nextColor() {
    final used = widget.state.data.accounts.map((x) => x.color).toSet();
    return AppConst.palette.map((c) => c.toARGB32()).firstWhere((c) => !used.contains(c),
        orElse: () => AppConst.palette.first.toARGB32());
  }

  @override
  void dispose() {
    for (final c in [name, inPct, inFixed, outPct, outFixed]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _pctValidator(String? v) {
    final n = _parse(v ?? '');
    return n < 0 || n >= 100 ? 'Entre 0 y 99' : null;
  }

  Future<void> save() async {
    if (!formKey.currentState!.validate()) return;
    final nav = Navigator.of(context);
    final acc = Account(
      id: a?.id ?? newId(),
      name: name.text.trim(),
      cur: cur,
      color: color,
      fee: a?.fee == null ? null : Map<String, dynamic>.from(a!.fee!),
    )
      ..setFee('in', _parse(inPct.text), _parse(inFixed.text))
      ..setFee('out', _parse(outPct.text), _parse(outFixed.text));
    await widget.state.saveAccount(acc);
    if (mounted) {
      toast(context, 'Cuenta guardada');
      nav.pop();
    }
  }

  Widget _feeRow(String title, TextEditingController pct, TextEditingController fixed) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: AppTextStyles.label),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(
                child: AppTextField(
                    controller: pct,
                    label: '% comisión',
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    validator: _pctValidator)),
            const SizedBox(width: 10),
            Expanded(
                child: AppTextField(
                    controller: fixed,
                    label: 'Fijo ($cur)',
                    keyboardType: const TextInputType.numberWithOptions(decimal: true))),
          ]),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final editing = a != null;
    final used = editing ? widget.state.accountUsage(a!.id) : 0;
    return FormPage(
      title: editing ? 'Editar cuenta' : 'Nueva cuenta',
      formKey: formKey,
      onSave: save,
      onDelete: editing
          ? () async {
              final ok = await widget.state.deleteAccount(a!.id);
              if (!ok && context.mounted) {
                toast(context, 'No se eliminó: la cuenta tiene $used movimiento(s) o es la única');
              }
            }
          : null,
      deleteTitle: 'Eliminar cuenta',
      deleteBody: used > 0
          ? 'Esta cuenta tiene $used movimiento(s). Para no descuadrar saldos no se puede eliminar.'
          : '¿Eliminar la cuenta "${a?.name}"?',
      children: [
        AppTextField(
            controller: name,
            label: 'Nombre de la cuenta',
            hint: 'Bancolombia, PayPal, Nequi…',
            autofocus: !editing,
            validator: (v) => requiredText(v, 'Escribe el nombre de la cuenta')),
        AppDropdown(
            label: 'Moneda de la cuenta',
            value: cur,
            options: AppConst.currencies,
            onChanged: (v) => setState(() => cur = v ?? cur)),
        const Text('COLOR', style: AppTextStyles.label),
        const SizedBox(height: 8),
        ColorChoices(selected: color, onSelect: (c) => setState(() => color = c)),
        const SizedBox(height: 20),
        const Text('Comisiones automáticas', style: AppTextStyles.title),
        const SizedBox(height: 4),
        const Text(
            'Al registrar un pago en esta cuenta se crea el gasto de comisión automáticamente; '
            'al transferir desde ella se sugiere la comisión de retiro.',
            style: AppTextStyles.caption),
        const SizedBox(height: 12),
        _feeRow('AL RECIBIR PAGOS', inPct, inFixed),
        _feeRow('AL RETIRAR / TRANSFERIR', outPct, outFixed),
      ],
    );
  }
}

/// Selector de color de la paleta de la app.
class ColorChoices extends StatelessWidget {
  final int selected;
  final ValueChanged<int> onSelect;
  const ColorChoices({super.key, required this.selected, required this.onSelect});

  @override
  Widget build(BuildContext context) => Wrap(spacing: 10, runSpacing: 10, children: [
        for (final c in AppConst.palette)
          InkWell(
            customBorder: const CircleBorder(),
            onTap: () => onSelect(c.toARGB32()),
            child: Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: c,
                shape: BoxShape.circle,
                border: Border.all(
                    color: c.toARGB32() == selected ? AppColors.text : Colors.transparent, width: 3),
              ),
            ),
          ),
      ]);
}
