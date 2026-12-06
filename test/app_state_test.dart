import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sebasgova_edicion/core/utils.dart';
import 'package:sebasgova_edicion/models/app_data.dart';
import 'package:sebasgova_edicion/models/client.dart';
import 'package:sebasgova_edicion/models/lead.dart';
import 'package:sebasgova_edicion/models/movement.dart';
import 'package:sebasgova_edicion/models/project.dart';
import 'package:sebasgova_edicion/models/transfer.dart';
import 'package:sebasgova_edicion/core/constants.dart';
import 'package:flutter/material.dart' show Color;
import 'package:sebasgova_edicion/services/app_state.dart';

Future<AppState> freshState() async {
  SharedPreferences.setMockInitialValues({});
  final s = AppState();
  await s.load();
  return s;
}

void main() {
  group('utils', () {
    test('parseMoney entiende COP y monedas con decimales', () {
      expect(parseMoney('1.234.567', 'COP'), 1234567);
      expect(parseMoney(r'$ 350.000', 'COP'), 350000);
      expect(parseMoney('1,234.50', 'USD'), 1234.5);
      expect(parseMoney('99,5', 'EUR'), 99.5);
      expect(parseMoney('', 'USD'), 0);
    });

    test('fmtCop agrupa miles con punto', () {
      expect(fmtCop(1234567), r'$1.234.567');
      expect(fmtCop(0), r'$0');
    });

    test('daysLeft: hoy es 0 y ayer es -1', () {
      expect(daysLeft(todayIso()), 0);
      expect(daysLeft(plusDaysIso(-1)), -1);
      expect(daysLeft(''), isNull);
    });
  });

  group('AppData JSON', () {
    test('ida y vuelta conserva campos desconocidos de la web', () {
      final web = {
        'clients': [
          {'id': 'a', 'name': 'Cliente A', 'status': 'active'}
        ],
        'projects': [
          {
            'id': 'p',
            'title': 'Proyecto',
            'client': 'Cliente A',
            'price': 100,
            'cur': 'USD',
            'monthly': true,
            'videos': [
              {'id': 'v1', 'title': 'Video 1'}
            ],
          }
        ],
        'transfers': [
          {'id': 't', 'from': 'paypal', 'to': 'bancolombia'}
        ],
        'settings': {
          'fx': {'COP': 1, 'USD': 4000, 'EUR': 4400},
          'modules': {'finance': true},
        },
      };
      final data = AppData.fromJson(web);
      expect(data.fx['USD'], 4000);
      final out = data.toJson();
      final project = (out['projects'] as List).first as Map;
      expect(project['monthly'], true);
      expect((project['videos'] as List).length, 1);
      expect((out['transfers'] as List).length, 1);
      expect(((out['settings'] as Map)['modules'] as Map)['finance'], true);
    });
  });

  group('AppState', () {
    test('pago de proyecto crea ingreso y reduce lo pendiente; se puede revertir', () async {
      final s = await freshState();
      await s.saveProject(Project(id: 'p1', title: 'Reel', price: 1000, cur: 'USD'));
      expect(s.projectPendingNative(s.projectById('p1')!), closeTo(1000, 0.001));

      await s.addPayment('p1', 400, 'USD', 'paypal', todayIso());
      expect(s.data.income.length, 1);
      expect(s.data.income.first.projectId, 'p1');
      expect(s.projectPendingNative(s.projectById('p1')!), closeTo(600, 0.001));
      expect(s.receivables().length, 1);

      final payId = s.projectById('p1')!.payments.first.id;
      await s.undoPayment('p1', payId);
      expect(s.data.income, isEmpty);
      expect(s.projectPendingNative(s.projectById('p1')!), closeTo(1000, 0.001));
    });

    test('pagar el total saca el proyecto de cuentas por cobrar', () async {
      final s = await freshState();
      await s.saveProject(Project(id: 'p1', title: 'VSL', price: 500000, cur: 'COP'));
      await s.addPayment('p1', 500000, 'COP', 'bancolombia', todayIso());
      expect(s.receivables(), isEmpty);
    });

    test('eliminar un proyecto elimina los ingresos de sus pagos', () async {
      final s = await freshState();
      await s.saveProject(Project(id: 'p1', title: 'X', price: 10, cur: 'USD'));
      await s.addPayment('p1', 10, 'USD', 'paypal', todayIso());
      await s.deleteProject('p1');
      expect(s.data.projects, isEmpty);
      expect(s.data.income, isEmpty);
    });

    test('saldos por cuenta consideran ingresos, gastos y transferencias', () async {
      final s = await freshState();
      await s.saveMovement(true, Movement(id: 'i', concept: 'Pago', amount: 100, cur: 'USD', account: 'paypal'));
      await s.saveMovement(false, Movement(id: 'e', concept: 'Gasto', amount: 20, cur: 'USD', account: 'paypal'));
      await s.saveTransfer(Transfer(
          id: 't', from: 'paypal', to: 'bancolombia', amount: 10, fromCur: 'USD', toAmount: 34370, toCur: 'COP'));
      final b = s.balances();
      expect(b['paypal'], closeTo(70, 0.001));
      expect(b['bancolombia'], closeTo(34370, 0.001));
    });

    test('convertir prospecto ganado crea cliente una sola vez', () async {
      final s = await freshState();
      await s.saveLead(Lead(id: 'l', name: 'Nómada', value: 150, cur: 'USD', stage: 'won', service: 'VSL'));
      await s.convertLeadToClient('l');
      await s.convertLeadToClient('l');
      expect(s.data.clients.length, 1);
      expect(s.data.clients.first.rate, 'US\$150.00 USD');
    });

    test('renombrar cliente actualiza sus proyectos', () async {
      final s = await freshState();
      await s.saveClient(Client(id: 'c', name: 'Viejo'));
      await s.saveProject(Project(id: 'p', title: 'P', client: 'Viejo'));
      await s.saveClient(Client(id: 'c', name: 'Nuevo'));
      expect(s.projectById('p')!.client, 'Nuevo');
    });

    test('exportar e importar reconstruye los mismos datos', () async {
      final s = await freshState();
      await s.loadDemo();
      final json = s.exportJson();
      final other = await freshState();
      await other.importJson(json);
      expect(other.data.projects.length, s.data.projects.length);
      expect(other.data.income.length, s.data.income.length);
      expect(other.totalBalanceCop, closeTo(s.totalBalanceCop, 0.01));
    });

    test('importar texto inválido lanza FormatException', () async {
      final s = await freshState();
      expect(() => s.importJson('[1,2,3]'), throwsFormatException);
      expect(() => s.importJson('{"otra":1}'), throwsFormatException);
    });

    test('los datos persisten entre sesiones', () async {
      SharedPreferences.setMockInitialValues({});
      final a = AppState();
      await a.load();
      await a.saveClient(Client(id: 'c', name: 'Persistente'));
      final b = AppState();
      await b.load();
      expect(b.data.clients.single.name, 'Persistente');
    });
  });

  group('Entrega final', () {
    test('cobrar en una cuenta con comisión crea el gasto y revertir lo elimina', () async {
      final s = await freshState();
      s.data.accounts.firstWhere((a) => a.id == 'paypal').setFee('in', 5, 0.3);
      await s.saveProject(Project(id: 'p1', title: 'Reel', price: 100, cur: 'USD'));
      await s.addPayment('p1', 100, 'USD', 'paypal', todayIso());
      expect(s.data.expenses.length, 1);
      expect(s.data.expenses.first.fee, isTrue);
      expect(s.data.expenses.first.amount, closeTo(5.3, 0.001));
      expect(s.balances()['paypal'], closeTo(94.7, 0.001));
      await s.undoPayment('p1', s.projectById('p1')!.payments.first.id);
      expect(s.data.expenses, isEmpty);
      expect(s.data.income, isEmpty);
    });

    test('eliminar el ingreso de un pago también borra su comisión', () async {
      final s = await freshState();
      s.data.accounts.firstWhere((a) => a.id == 'paypal').setFee('in', 10, 0);
      await s.saveProject(Project(id: 'p1', title: 'X', price: 50, cur: 'USD'));
      await s.addPayment('p1', 50, 'USD', 'paypal', todayIso());
      await s.deleteMovement(true, s.data.income.first.id);
      expect(s.data.expenses, isEmpty);
      expect(s.projectById('p1')!.payments, isEmpty);
    });

    test('transferencia con comisión descuenta el origen y suma al destino', () async {
      final s = await freshState();
      await s.saveMovement(true, Movement(id: 'i', concept: 'Pago', amount: 200, cur: 'USD', account: 'paypal'));
      await s.saveTransfer(Transfer(id: 't', from: 'paypal', to: 'payoneer', amount: 100, fromCur: 'USD',
          toCur: 'USD', feeAmount: 2, feeCur: 'USD'));
      final b = s.balances();
      expect(b['paypal'], closeTo(98, 0.001));
      expect(b['payoneer'], closeTo(100, 0.001));
      expect(s.feesTotalCop, closeTo(2 * s.fxOf('USD'), 0.01));
      await s.deleteTransfer('t');
      expect(s.balances()['paypal'], closeTo(200, 0.001));
    });

    test('comisión de retiro sugerida respeta porcentaje y valor fijo', () async {
      final s = await freshState();
      s.data.accounts.firstWhere((a) => a.id == 'payoneer').setFee('out', 2, 1);
      final r = s.accFee('payoneer', 100, 'USD', 'out')!;
      expect(r.fee, closeTo(3, 0.001));
      expect(r.net, closeTo(97, 0.001));
      expect(s.accFee('bancolombia', 100, 'COP', 'out'), isNull);
    });

    test('etapas: crear, reordenar y eliminar mueve el trabajo', () async {
      final s = await freshState();
      await s.saveStage(const StageDef('color', 'Color', Color(0xFF3F9FD6)));
      expect(s.stages.length, 6);
      await s.reorderStages(5, 2); // "Color" queda en la posición 2
      expect(s.stages[2].id, 'color');
      await s.saveProject(Project(id: 'p', title: 'P', stage: 'color'));
      expect(await s.deleteStage('color'), isTrue);
      expect(s.projectById('p')!.stage, s.stages.first.id);
      expect(s.finalStageId, 'delivered');
    });

    test('no se puede dejar el tablero con menos de 2 etapas', () async {
      final s = await freshState();
      while (s.stages.length > 2) {
        await s.deleteStage(s.stages.first.id);
      }
      expect(await s.deleteStage(s.stages.first.id), isFalse);
      expect(s.stages.length, 2);
    });

    test('cuentas: no se elimina una cuenta con movimientos', () async {
      final s = await freshState();
      await s.saveMovement(true, Movement(id: 'i', concept: 'X', amount: 1, cur: 'USD', account: 'paypal'));
      expect(await s.deleteAccount('paypal'), isFalse);
      expect(await s.deleteAccount('arq'), isTrue);
      expect(s.data.accounts.any((a) => a.id == 'arq'), isFalse);
    });

    test('tandas crean videos y el avance cuenta los de la última etapa', () async {
      final s = await freshState();
      await s.saveProject(Project(id: 'm', title: 'Plan', monthly: true, vidGoal: 6));
      final b = await s.addBatch('m', 'Tanda 1', plusDaysIso(5), 3);
      final p = s.projectById('m')!;
      expect(p.videos.length, 3);
      expect(p.videos.every((v) => v.batch == b!.id && v.stage == s.firstStageId), isTrue);
      await s.moveVideo('m', p.videos.first.id, s.finalStageId);
      expect(s.monthlyDone(p), 1);
      await s.deleteBatch('m', b!.id);
      expect(p.batches, isEmpty);
      expect(p.videos.length, 3);
      expect(p.videos.every((v) => v.batch == null), isTrue);
    });

    test('etapas, videos y transferencias sobreviven exportar/importar', () async {
      final s = await freshState();
      await s.loadDemo();
      await s.saveStage(const StageDef('x', 'Extra', Color(0xFF009E73)));
      final other = await freshState();
      await other.importJson(s.exportJson());
      expect(other.stages.map((e) => e.id), s.stages.map((e) => e.id));
      expect(other.stages.last.color, s.stages.last.color);
      expect(other.projectById('p1')!.videos.length, 8);
      expect(other.projectById('p1')!.batches.length, 2);
      expect(other.data.transfers.single.toAmount, 1680000);
      expect(other.account('paypal')!.feePct('in'), 5.4);
    });

    test('ingresos por servicio agrupan los pagos de proyectos', () async {
      final s = await freshState();
      await s.saveProject(Project(id: 'a', title: 'A', service: 'VSL', price: 10, cur: 'USD'));
      await s.addPayment('a', 10, 'USD', 'arq', todayIso());
      await s.saveMovement(true, Movement(id: 'x', concept: 'Suelto', amount: 1000, account: 'bancolombia'));
      final m = Map.fromEntries(s.incomeByService());
      expect(m['VSL'], closeTo(10 * s.fxOf('USD'), 0.01));
      expect(m['Otros ingresos'], 1000);
    });
  });
}