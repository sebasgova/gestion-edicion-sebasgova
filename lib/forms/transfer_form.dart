import 'package:flutter/material.dart';
import '../core/utils.dart';
import '../models/transfer.dart';
import '../services/app_state.dart';
import '../theme/app_text_styles.dart';
import '../widgets/common.dart';
import '../widgets/fields.dart';
import '../widgets/form_page.dart';

/// Transferencia entre cuentas propias, con comisión y cambio de moneda opcionales.
class TransferForm extends StatefulWidget {
  final AppState state;
  final Transfer? initial;
  const TransferForm({super.key, required this.state, this.initial});

  @override
  State<TransferForm> createState() => _TransferFormState();
}

class _TransferFormState extends State<TransferForm> {
  final formKey = GlobalKey<FormState>();
  AppState get state => widget.state;

  late String from = widget.initial?.from ?? state.data.accounts.first.id;
  late String to = widget.initial?.to ??
      (state.data.accounts.length > 1 ? state.data.accounts[1].id : state.data.accounts.first.id);
  late String cur = widget.initial?.fromCur ?? _curOf(from);
  late final amount = TextEditingController(text: moneyToField(widget.initial?.amount ?? 0, cur));
  late final toAmount = TextEditingController(
      text: widget.initial?.toAmount == null ? '' : moneyToField(widget.initial!.toAmount!, _curOf(to)));
  late final date = TextEditingController(text: widget.initial?.date ?? todayIso());
  late bool hasFee = (widget.initial?.feeAmount ?? 0) > 0;
  late String feeCur = widget.initial?.feeCur ?? cur;
  late final fee = TextEditingController(text: moneyToField(widget.initial?.feeAmount ?? 0, feeCur));

  String _curOf(String accId) => state.account(accId)?.cur ?? 'COP';

  @override
  void initState() {
    super.initState();
    amount.addListener(_refresh);
  }

  void _refresh() => setState(() {});

  @override
  void dispose() {
    for (final c in [amount, toAmount, date, fee]) {
      c.dispose();
    }
    super.dispose();
  }

  /// Sugiere la comisión de salida configurada en la cuenta origen.
  void _suggestFee() {
    final r = state.accFee(from, parseMoney(amount.text, cur), cur, 'out');
    if (r != null) {
      setState(() {
        hasFee = true;
        feeCur = cur;
        fee.text = moneyToField(r.fee, cur);
      });
    }
  }

  Future<void> save() async {
    if (from == to) {
      toast(context, 'Elige una cuenta destino distinta a la de origen');
      return;
    }
    if (!formKey.currentState!.validate()) return;
    final nav = Navigator.of(context);
    final toCur = _curOf(to);
    await state.saveTransfer(Transfer(
      id: widget.initial?.id ?? newId(),
      from: from,
      to: to,
      amount: parseMoney(amount.text, cur),
      fromCur: cur,
      toAmount: toAmount.text.trim().isEmpty ? null : parseMoney(toAmount.text, toCur),
      toCur: toCur,
      date: date.text.isEmpty ? todayIso() : date.text,
      feeAmount: hasFee ? parseMoney(fee.text, feeCur) : 0,
      feeCur: hasFee ? feeCur : null,
    ));
    if (mounted) {
      toast(context, widget.initial == null ? 'Transferencia registrada' : 'Transferencia actualizada');
      nav.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final accounts = state.data.accounts;
    final labels = {for (final a in accounts) a.id: '${a.name} (${a.cur})'};
    final toCur = _curOf(to);
    final editing = widget.initial != null;
    final amt = parseMoney(amount.text, cur);
    final estimate = cur == toCur ? amt : state.toCop(amt, cur) / state.fxOf(toCur);
    return FormPage(
      title: editing ? 'Editar transferencia' : 'Transferencia entre cuentas',
      formKey: formKey,
      onSave: save,
      onDelete: editing ? () => state.deleteTransfer(widget.initial!.id) : null,
      deleteTitle: 'Eliminar transferencia',
      deleteBody: 'Los saldos de ambas cuentas se recalcularán.',
      children: [
        AppDropdown(
            label: 'Desde la cuenta',
            value: from,
            options: accounts.map((a) => a.id).toList(),
            labels: labels,
            onChanged: (v) => setState(() {
                  from = v ?? from;
                  cur = _curOf(from);
                })),
        AppDropdown(
            label: 'Hacia la cuenta',
            value: to,
            options: accounts.map((a) => a.id).toList(),
            labels: labels,
            onChanged: (v) => setState(() => to = v ?? to)),
        MoneyRow(
            amount: amount,
            cur: cur,
            label: 'Monto que sale',
            required: true,
            onCurChanged: (v) => setState(() => cur = v)),
        if (cur != toCur) ...[
          AppTextField(
            controller: toAmount,
            label: 'Monto que llega en $toCur (opcional)',
            hint: amt > 0 ? 'Según tu tasa: ${fmtNative(estimate, toCur)}' : null,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
          ),
        ],
        DateField(controller: date, label: 'Fecha'),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('La transferencia tuvo comisión'),
          value: hasFee,
          onChanged: (v) {
            setState(() => hasFee = v);
            if (v && fee.text.isEmpty) _suggestFee();
          },
        ),
        if (hasFee) ...[
          MoneyRow(
              amount: fee,
              cur: feeCur,
              label: 'Comisión',
              required: true,
              onCurChanged: (v) => setState(() => feeCur = v)),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: _suggestFee,
              icon: const Icon(Icons.auto_fix_high, size: 18),
              label: const Text('Calcular con la comisión de la cuenta'),
            ),
          ),
          Text(
            state.account(from)?.hasFee('out') == true
                ? 'La cuenta origen tiene una comisión de retiro configurada en Ajustes.'
                : 'Puedes configurar comisiones automáticas por cuenta en Ajustes > Cuentas.',
            style: AppTextStyles.caption,
          ),
        ],
      ],
    );
  }
}
