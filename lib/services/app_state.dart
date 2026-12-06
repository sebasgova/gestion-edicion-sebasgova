import 'dart:convert';
import 'dart:ui' show Color;
import 'package:flutter/foundation.dart';
import '../core/constants.dart';
import '../core/utils.dart';
import '../models/account.dart';
import '../models/app_data.dart';
import '../models/client.dart';
import '../models/lead.dart';
import '../models/movement.dart';
import '../models/project.dart';
import '../models/task_item.dart';
import '../models/transfer.dart';
import '../models/video.dart';
import 'demo_data.dart';
import 'storage_service.dart';

/// Resultado de calcular una comisión: lo que se cobra y lo que queda.
class FeeResult {
  final double fee;
  final double net;
  FeeResult(this.fee, this.net);
}

/// Cuenta por cobrar de un proyecto.
class Receivable {
  final Project project;
  final double totalCop;
  final double paidCop;
  final int overdueDays;
  Receivable(this.project, this.totalCop, this.paidCop, this.overdueDays);
  double get pendingCop => totalCop - paidCop;
  int get pct => totalCop == 0 ? 0 : (paidCop / totalCop * 100).round().clamp(0, 100);
}

class MonthPoint {
  final String label;
  final double income;
  final double expense;
  MonthPoint(this.label, this.income, this.expense);
}

/// Estado global + reglas de negocio. Las pantallas solo llaman a estos métodos.
class AppState extends ChangeNotifier {
  AppState({StorageService? storage}) : _storage = storage ?? StorageService();

  final StorageService _storage;
  AppData data = AppData();
  bool ready = false;

  Future<void> load() async {
    data = await _storage.read() ?? AppData();
    ready = true;
    notifyListeners();
  }

  Future<void> _commit() async {
    notifyListeners();
    await _storage.write(data);
  }

  void _put<T>(List<T> list, T item, String Function(T) idOf) {
    final i = list.indexWhere((e) => idOf(e) == idOf(item));
    if (i < 0) {
      list.add(item);
    } else {
      list[i] = item;
    }
  }

  // ---------------- Etapas del tablero ----------------
  List<StageDef> get stages => data.stages;

  StageDef stage(String id) => stages.firstWhere(
        (s) => s.id == id,
        orElse: () => StageDef(id, id, const Color(0xFF6A7382)),
      );

  String get firstStageId => stages.first.id;

  /// La última etapa se considera "terminado/entregado".
  String get finalStageId => stages.last.id;

  bool isFinished(Project p) => p.stage == finalStageId;

  /// Proyectos y videos que están en la etapa.
  int stageUsage(String id) =>
      data.projects.where((p) => p.stage == id).length +
      data.projects.fold(0, (n, p) => n + p.videos.where((v) => v.stage == id).length);

  Future<void> saveStage(StageDef s) async {
    _put(data.stages, s, (e) => e.id);
    await _commit();
  }

  Future<void> reorderStages(int oldIndex, int newIndex) async {
    if (newIndex > oldIndex) newIndex--;
    final s = data.stages.removeAt(oldIndex);
    data.stages.insert(newIndex, s);
    await _commit();
  }

  /// Elimina una etapa y pasa su trabajo a otra. Siempre deben quedar al menos 2.
  Future<bool> deleteStage(String id) async {
    if (stages.length <= 2) return false;
    final target = stages.firstWhere((s) => s.id != id).id;
    for (final p in data.projects) {
      if (p.stage == id) p.stage = target;
      for (final v in p.videos) {
        if (v.stage == id) v.stage = target;
      }
    }
    data.stages.removeWhere((s) => s.id == id);
    await _commit();
    return true;
  }

  // ---------------- Cuentas ----------------
  Future<void> saveAccount(Account a) async {
    _put(data.accounts, a, (e) => e.id);
    await _commit();
  }

  int accountUsage(String id) =>
      data.income.where((m) => m.account == id).length +
      data.expenses.where((m) => m.account == id).length +
      data.transfers.where((t) => t.from == id || t.to == id).length;

  /// Solo se elimina si no tiene movimientos y no es la única cuenta.
  Future<bool> deleteAccount(String id) async {
    if (data.accounts.length <= 1 || accountUsage(id) > 0) return false;
    data.accounts.removeWhere((a) => a.id == id);
    await _commit();
    return true;
  }

  /// Comisión que cobra la cuenta al recibir (`in`) o enviar (`out`) un monto.
  FeeResult? accFee(String accountId, double amount, String cur, String dir) {
    final a = account(accountId);
    if (a == null || !a.hasFee(dir) || amount <= 0) return null;
    final fixed = a.feeFixed(dir) > 0 ? toCop(a.feeFixed(dir), a.cur) / fxOf(cur) : 0.0;
    var fee = roundCur(amount * a.feePct(dir) / 100 + fixed, cur);
    if (fee > amount) fee = amount;
    if (fee <= 0) return null;
    return FeeResult(fee, roundCur(amount - fee, cur));
  }

  // ---------------- Clientes ----------------
  Future<void> saveClient(Client c) async {
    final prev = data.clients.where((e) => e.id == c.id).toList();
    // Si cambió el nombre, se actualizan proyectos y tareas que lo referencian.
    if (prev.isNotEmpty && prev.first.name != c.name) {
      final old = prev.first.name;
      for (final p in data.projects.where((p) => p.client == old)) {
        p.client = c.name;
      }
      for (final t in data.tasks.where((t) => t.client == old)) {
        t.client = c.name;
      }
    }
    _put(data.clients, c, (e) => e.id);
    await _commit();
  }

  Future<void> deleteClient(String id) async {
    data.clients.removeWhere((e) => e.id == id);
    await _commit();
  }

  List<Project> projectsOfClient(String name) =>
      data.projects.where((p) => p.client == name).toList();

  // ---------------- Proyectos ----------------
  Future<void> saveProject(Project p) async {
    _put(data.projects, p, (e) => e.id);
    await _commit();
  }

  Future<void> moveProject(String id, String stage) async {
    final p = data.projects.firstWhere((e) => e.id == id);
    p.stage = stage;
    await _commit();
  }

  /// Elimina el proyecto y los movimientos que se generaron por sus pagos.
  Future<void> deleteProject(String id) async {
    data.projects.removeWhere((e) => e.id == id);
    data.income.removeWhere((e) => e.projectId == id);
    data.expenses.removeWhere((e) => e.projectId == id);
    await _commit();
  }

  Project? projectById(String id) {
    for (final p in data.projects) {
      if (p.id == id) return p;
    }
    return null;
  }

  Future<void> addPayment(String projectId, double amount, String cur, String account, String date) async {
    final p = projectById(projectId);
    if (p == null) return;
    final incId = newId();
    data.income.add(Movement(
        id: incId, concept: 'Pago · ${p.title}', amount: amount, cur: cur,
        account: account, date: date, projectId: projectId));
    // Si la cuenta cobra comisión por recibir dinero, se registra como gasto enlazado.
    String? feeId;
    final fee = accFee(account, amount, cur, 'in');
    if (fee != null) {
      feeId = newId();
      data.expenses.add(Movement(
          id: feeId, concept: 'Comisión ${accountName(account)} · ${p.title}', amount: fee.fee,
          cur: cur, account: account, date: date, projectId: projectId, fee: true));
    }
    p.payments.add(Payment(
        id: newId(), amount: amount, cur: cur, account: account, date: date, incomeId: incId,
        feeExpenseId: feeId));
    await _commit();
  }

  // ---------------- Videos y tandas (proyectos mensuales) ----------------
  int monthlyDone(Project p) => p.videos.where((v) => v.stage == finalStageId).length;

  Future<void> saveVideo(String projectId, Video v) async {
    final p = projectById(projectId);
    if (p == null) return;
    _put(p.videos, v, (e) => e.id);
    await _commit();
  }

  Future<void> moveVideo(String projectId, String videoId, String stage) async {
    final p = projectById(projectId);
    if (p == null) return;
    for (final v in p.videos.where((v) => v.id == videoId)) {
      v.stage = stage;
    }
    await _commit();
  }

  Future<void> deleteVideo(String projectId, String videoId) async {
    projectById(projectId)?.videos.removeWhere((v) => v.id == videoId);
    await _commit();
  }

  /// Crea una tanda con [count] videos nuevos en la primera etapa.
  Future<Batch?> addBatch(String projectId, String name, String due, int count,
      {String editor = ''}) async {
    final p = projectById(projectId);
    if (p == null) return null;
    final b = Batch(id: newId(), name: name.trim().isEmpty ? 'Tanda ${p.batches.length + 1}' : name.trim(), due: due);
    p.batches.add(b);
    for (var i = 0; i < count; i++) {
      p.videos.add(Video(
          id: newId(), title: 'Video ${p.videos.length + 1}', stage: firstStageId, editor: editor, batch: b.id));
    }
    await _commit();
    return b;
  }

  /// Elimina la tanda; sus videos se borran o quedan sueltos según [withVideos].
  Future<void> deleteBatch(String projectId, String batchId, {bool withVideos = false}) async {
    final p = projectById(projectId);
    if (p == null) return;
    if (withVideos) {
      p.videos.removeWhere((v) => v.batch == batchId);
    } else {
      for (final v in p.videos.where((v) => v.batch == batchId)) {
        v.batch = null;
      }
    }
    p.batches.removeWhere((b) => b.id == batchId);
    await _commit();
  }

  Future<void> undoPayment(String projectId, String paymentId) async {
    final p = projectById(projectId);
    if (p == null) return;
    final pay = p.payments.where((x) => x.id == paymentId).toList();
    if (pay.isEmpty) return;
    data.income.removeWhere((i) => i.id == pay.first.incomeId);
    if (pay.first.feeExpenseId != null) {
      data.expenses.removeWhere((e) => e.id == pay.first.feeExpenseId);
    }
    p.payments.removeWhere((x) => x.id == paymentId);
    await _commit();
  }

  // ---------------- Pipeline ----------------
  Future<void> saveLead(Lead l) async {
    _put(data.leads, l, (e) => e.id);
    await _commit();
  }

  Future<void> moveLead(String id, String stage, {String lostReason = ''}) async {
    final l = data.leads.firstWhere((e) => e.id == id);
    l.stage = stage;
    l.lostReason = stage == 'lost' ? lostReason : '';
    await _commit();
  }

  Future<void> deleteLead(String id) async {
    data.leads.removeWhere((e) => e.id == id);
    await _commit();
  }

  bool clientExists(String name) =>
      data.clients.any((c) => c.name.toLowerCase() == name.toLowerCase());

  /// Crea un cliente copiando los datos del prospecto ganado.
  Future<void> convertLeadToClient(String leadId) async {
    final l = data.leads.firstWhere((e) => e.id == leadId);
    if (clientExists(l.name)) return;
    final sym = l.cur == 'COP' ? r'$' : l.cur == 'USD' ? r'US$' : '€';
    final amount = l.cur == 'COP' ? fmtInt(l.value) : l.value.toStringAsFixed(2);
    data.clients.add(Client(
      id: newId(),
      name: l.name,
      contact: l.contact,
      type: l.service.isEmpty ? 'Otro' : l.service,
      status: 'active',
      rate: l.value > 0 ? '$sym$amount ${l.cur}' : '',
      notes: l.notes.isNotEmpty
          ? 'Del pipeline: ${l.notes}'
          : 'Convertido desde el pipeline de ventas.',
    ));
    await _commit();
  }

  // ---------------- Tareas ----------------
  Future<void> saveTask(TaskItem t) async {
    _put(data.tasks, t, (e) => e.id);
    await _commit();
  }

  Future<void> toggleTask(String id) async {
    final t = data.tasks.firstWhere((e) => e.id == id);
    t.done = !t.done;
    await _commit();
  }

  Future<void> deleteTask(String id) async {
    data.tasks.removeWhere((e) => e.id == id);
    await _commit();
  }

  Future<void> clearDoneTasks() async {
    data.tasks.removeWhere((e) => e.done);
    await _commit();
  }

  // ---------------- Finanzas ----------------
  Future<void> saveMovement(bool isIncome, Movement m) async {
    _put(isIncome ? data.income : data.expenses, m, (e) => e.id);
    // Si el ingreso viene de un pago de proyecto, el pago se mantiene sincronizado.
    if (isIncome && m.projectId != null) {
      final p = projectById(m.projectId!);
      if (p != null) {
        for (final pay in p.payments.where((x) => x.incomeId == m.id)) {
          pay.amount = m.amount;
          pay.cur = m.cur;
          pay.account = m.account;
          pay.date = m.date;
        }
      }
    }
    await _commit();
  }

  Future<void> deleteMovement(bool isIncome, String id) async {
    if (isIncome) {
      final m = data.income.where((e) => e.id == id).toList();
      if (m.isNotEmpty && m.first.projectId != null) {
        final p = projectById(m.first.projectId!);
        // La comisión que generó ese pago también se elimina.
        for (final pay in p?.payments.where((x) => x.incomeId == id) ?? const <Payment>[]) {
          if (pay.feeExpenseId != null) data.expenses.removeWhere((e) => e.id == pay.feeExpenseId);
        }
        p?.payments.removeWhere((x) => x.incomeId == id);
      }
      data.income.removeWhere((e) => e.id == id);
    } else {
      data.expenses.removeWhere((e) => e.id == id);
    }
    await _commit();
  }

  double fxOf(String cur) => data.fx[cur] ?? 1;

  double toCop(double amount, String cur) => amount * fxOf(cur);

  Account? account(String id) {
    for (final a in data.accounts) {
      if (a.id == id) return a;
    }
    return null;
  }

  String accountName(String id) => account(id)?.name ?? 'Cuenta eliminada';

  double projectPaidCop(Project p) =>
      p.payments.fold(0.0, (s, pay) => s + toCop(pay.amount, pay.cur));

  /// Lo que falta por cobrar, expresado en la moneda del proyecto.
  double projectPendingNative(Project p) {
    final pending = toCop(p.price, p.cur) - projectPaidCop(p);
    if (pending <= 0) return 0;
    return pending / fxOf(p.cur);
  }

  List<Receivable> receivables() {
    final list = <Receivable>[];
    for (final p in data.projects.where((p) => p.price > 0)) {
      final total = toCop(p.price, p.cur);
      final paid = projectPaidCop(p);
      if (total - paid <= 0) continue;
      final dl = daysLeft(p.due);
      list.add(Receivable(p, total, paid, dl == null ? 0 : (dl < 0 ? -dl : 0)));
    }
    list.sort((a, b) {
      final byOverdue = b.overdueDays.compareTo(a.overdueDays);
      return byOverdue != 0 ? byOverdue : b.pendingCop.compareTo(a.pendingCop);
    });
    return list;
  }

  double get receivableTotalCop => receivables().fold(0.0, (s, r) => s + r.pendingCop);

  /// Saldo de cada cuenta en su propia moneda (incluye transferencias importadas).
  Map<String, double> balances() {
    final b = <String, double>{for (final a in data.accounts) a.id: 0.0};
    double inAccount(String accId, double amount, String cur) {
      final a = account(accId);
      return toCop(amount, cur) / fxOf(a?.cur ?? 'COP');
    }

    for (final i in data.income) {
      if (b.containsKey(i.account)) b[i.account] = b[i.account]! + inAccount(i.account, i.amount, i.cur);
    }
    for (final e in data.expenses) {
      if (b.containsKey(e.account)) b[e.account] = b[e.account]! - inAccount(e.account, e.amount, e.cur);
    }
    for (final t in data.transfers) {
      if (b.containsKey(t.from)) {
        var out = inAccount(t.from, t.amount, t.fromCur);
        if (t.feeAmount > 0) out += inAccount(t.from, t.feeAmount, t.feeCur ?? t.fromCur);
        b[t.from] = b[t.from]! - out;
      }
      if (b.containsKey(t.to)) {
        final received = t.toAmount ?? t.amount;
        final rcur = t.toAmount != null ? t.toCur : t.fromCur;
        b[t.to] = b[t.to]! + inAccount(t.to, received, rcur);
      }
    }
    return b;
  }

  // ---------------- Transferencias ----------------
  Future<void> saveTransfer(Transfer t) async {
    _put(data.transfers, t, (e) => e.id);
    await _commit();
  }

  Future<void> deleteTransfer(String id) async {
    data.transfers.removeWhere((t) => t.id == id);
    await _commit();
  }

  /// Total de comisiones (COP): gastos marcados como comisión + comisiones de transferencias.
  double get feesTotalCop =>
      data.expenses.where((e) => e.fee).fold(0.0, (s, e) => s + toCop(e.amount, e.cur)) +
      data.transfers.fold(0.0, (s, t) => s + toCop(t.feeAmount, t.feeCur ?? t.fromCur));

  /// Ingresos (COP) agrupados por servicio del proyecto; los sueltos van a "Otros ingresos".
  List<MapEntry<String, double>> incomeByService() {
    final m = <String, double>{};
    for (final i in data.income) {
      final p = i.projectId == null ? null : projectById(i.projectId!);
      final key = p == null || p.service.isEmpty ? 'Otros ingresos' : p.service;
      m[key] = (m[key] ?? 0) + toCop(i.amount, i.cur);
    }
    return m.entries.where((e) => e.value > 0).toList()..sort((a, b) => b.value.compareTo(a.value));
  }

  double get totalBalanceCop {
    final b = balances();
    return data.accounts.fold(0.0, (s, a) => s + (b[a.id] ?? 0) * fxOf(a.cur));
  }

  /// Ingresos y gastos (en COP) de los últimos [n] meses, el más reciente al final.
  List<MonthPoint> monthlySeries(int n) {
    final now = DateTime.now();
    final points = <MonthPoint>[];
    for (var k = n - 1; k >= 0; k--) {
      final m = DateTime(now.year, now.month - k, 1);
      final prefix = '${m.year.toString().padLeft(4, '0')}-${m.month.toString().padLeft(2, '0')}';
      double sum(List<Movement> l) => l
          .where((e) => e.date.startsWith(prefix))
          .fold(0.0, (s, e) => s + toCop(e.amount, e.cur));
      points.add(MonthPoint(monthNames[m.month - 1].substring(0, 3), sum(data.income), sum(data.expenses)));
    }
    return points;
  }

  double get incomeThisMonthCop => monthlySeries(1).last.income;
  double get expensesThisMonthCop => monthlySeries(1).last.expense;

  // ---------------- Ajustes ----------------
  Future<void> setFx(double usd, double eur) async {
    if (usd > 0) data.fx['USD'] = usd;
    if (eur > 0) data.fx['EUR'] = eur;
    data.fx['COP'] = 1;
    await _commit();
  }

  Future<void> setEditors(List<String> editors) async {
    data.editors = editors.where((e) => e.trim().isNotEmpty).map((e) => e.trim()).toList();
    await _commit();
  }

  Future<void> setCapacity(int n) async {
    data.capacity = n < 1 ? 1 : n;
    await _commit();
  }

  Future<void> clearAll() async {
    data = AppData();
    await _commit();
  }

  Future<void> loadDemo() async {
    data = buildDemoData();
    await _commit();
  }

  // ---------------- Respaldo ----------------
  String exportJson() => const JsonEncoder.withIndent('  ').convert(data.toJson());

  /// Reemplaza los datos con un JSON exportado (de esta app o de la versión web).
  /// Lanza [FormatException] si el texto no es válido.
  Future<void> importJson(String raw) async {
    final decoded = jsonDecode(raw);
    if (decoded is! Map) throw const FormatException('El JSON debe ser un objeto');
    final map = Map<String, dynamic>.from(decoded);
    if (!map.containsKey('clients') && !map.containsKey('projects') && !map.containsKey('settings')) {
      throw const FormatException('No parece un respaldo de Sebasgova Edición');
    }
    data = AppData.fromJson(map);
    await _commit();
  }
}
