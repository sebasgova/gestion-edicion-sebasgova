import '../core/utils.dart';

/// Movimiento de dinero entre dos cuentas propias (mismo formato que la web).
class Transfer {
  final String id;
  String from;
  String to;
  double amount; // lo que sale de la cuenta origen
  String fromCur;
  double? toAmount; // lo que llega (si hubo cambio de moneda); null = mismo monto
  String toCur;
  String date;
  double feeAmount; // comisión cobrada por la cuenta origen
  String? feeCur;

  Transfer({
    required this.id,
    required this.from,
    required this.to,
    required this.amount,
    this.fromCur = 'COP',
    this.toAmount,
    this.toCur = 'COP',
    this.date = '',
    this.feeAmount = 0,
    this.feeCur,
  });

  factory Transfer.fromJson(Map<String, dynamic> j) {
    final fromCur = asStr(j['fromCur'], 'COP');
    return Transfer(
      id: asStr(j['id'], newId()),
      from: asStr(j['from']),
      to: asStr(j['to']),
      amount: asNum(j['amount']),
      fromCur: fromCur,
      toAmount: j['toAmount'] == null ? null : asNum(j['toAmount']),
      toCur: asStr(j['toCur'], fromCur),
      date: asStr(j['date']),
      feeAmount: asNum(j['feeAmount']),
      feeCur: j['feeCur'] == null ? null : asStr(j['feeCur']),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'from': from,
        'to': to,
        'amount': amount,
        'fromCur': fromCur,
        'toAmount': toAmount,
        'toCur': toCur,
        'date': date,
        'feeAmount': feeAmount,
        'feeCur': feeCur,
      };
}
