import 'package:flutter/material.dart';
import '../core/utils.dart';
import '../forms/task_form.dart';
import '../services/app_state.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../widgets/common.dart';
import 'project_detail_screen.dart';

/// Agenda combinada de entregas (proyectos, tandas de videos y tareas):
/// vista de lista o calendario mensual.
class DeliveriesScreen extends StatefulWidget {
  final AppState state;
  const DeliveriesScreen({super.key, required this.state});

  @override
  State<DeliveriesScreen> createState() => _DeliveriesScreenState();
}

class _DeliveriesScreenState extends State<DeliveriesScreen> {
  bool calendar = false;
  DateTime month = DateTime(DateTime.now().year, DateTime.now().month);
  String selected = todayIso();

  AppState get state => widget.state;

  List<_Item> _items() {
    final d = state.data;
    void openProject(String id) => Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => ProjectDetailScreen(state: state, projectId: id)));
    return <_Item>[
      for (final p in d.projects.where((p) => p.stage != state.finalStageId && p.due.isNotEmpty))
        _Item(
          date: p.due,
          title: p.title,
          sub: '${p.client.isEmpty ? 'Sin cliente' : p.client} · ${p.service} · ${state.stage(p.stage).name}',
          kind: 'Proyecto',
          color: AppColors.blue,
          onTap: () => openProject(p.id),
        ),
      for (final p in d.projects)
        for (final b in p.batches.where((b) => b.due.isNotEmpty))
          if (p.videos.any((v) => v.batch == b.id && v.stage != state.finalStageId))
            _Item(
              date: b.due,
              title: '${b.name} · ${p.title}',
              sub: '${p.videos.where((v) => v.batch == b.id && v.stage != state.finalStageId).length} video(s) pendientes',
              kind: 'Tanda',
              color: AppColors.purple,
              onTap: () => openProject(p.id),
            ),
      for (final t in d.tasks.where((t) => !t.done && t.due.isNotEmpty))
        _Item(
          date: t.due,
          title: t.text,
          sub: t.client.isEmpty ? 'Sin cliente' : t.client,
          kind: 'Tarea',
          color: AppColors.gold,
          onTap: () => Navigator.of(context)
              .push(MaterialPageRoute(builder: (_) => TaskForm(state: state, initial: t))),
        ),
    ]..sort((a, b) => a.date.compareTo(b.date));
  }

  @override
  Widget build(BuildContext context) {
    final items = _items();
    final week = items.where((e) {
      final dl = daysLeft(e.date);
      return dl != null && dl >= 0 && dl <= 7;
    }).length;

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SectionHeader(
        title: 'Entregas',
        subtitle: 'Proyectos, tandas y tareas con fecha · $week en los próximos 7 días',
        actions: [
          SegmentedButton<bool>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: false, icon: Icon(Icons.view_list_outlined, size: 18), label: Text('Lista')),
              ButtonSegment(
                  value: true, icon: Icon(Icons.calendar_month_outlined, size: 18), label: Text('Calendario')),
            ],
            selected: {calendar},
            onSelectionChanged: (s) => setState(() => calendar = s.first),
          ),
        ],
      ),
      Expanded(
        child: calendar
            ? _calendarView(items)
            : items.isEmpty
                ? const EmptyState(icon: Icons.event_available_outlined, text: 'Sin entregas ni tareas con fecha')
                : ListView.separated(
                    itemCount: items.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, i) => _row(items[i]),
                  ),
      ),
    ]);
  }

  // ---------- Calendario ----------
  Widget _calendarView(List<_Item> items) {
    final byDay = <String, List<_Item>>{};
    for (final it in items) {
      byDay.putIfAbsent(it.date, () => []).add(it);
    }
    final first = DateTime(month.year, month.month, 1);
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    final offset = first.weekday - 1; // semana inicia el lunes
    final cells = ((offset + daysInMonth) / 7).ceil() * 7;
    final dayItems = byDay[selected] ?? const <_Item>[];
    final today = todayIso();

    return ListView(children: [
      AppCard(
        padding: const EdgeInsets.all(12),
        child: Column(children: [
          Row(children: [
            IconButton(
              tooltip: 'Mes anterior',
              icon: const Icon(Icons.chevron_left),
              onPressed: () => setState(() => month = DateTime(month.year, month.month - 1)),
            ),
            Expanded(
              child: Text('${monthNames[month.month - 1]} ${month.year}',
                  textAlign: TextAlign.center, style: AppTextStyles.title),
            ),
            TextButton(
              onPressed: () => setState(() {
                month = DateTime(DateTime.now().year, DateTime.now().month);
                selected = today;
              }),
              child: const Text('Hoy'),
            ),
            IconButton(
              tooltip: 'Mes siguiente',
              icon: const Icon(Icons.chevron_right),
              onPressed: () => setState(() => month = DateTime(month.year, month.month + 1)),
            ),
          ]),
          const SizedBox(height: 6),
          Row(children: [
            for (final d in const ['L', 'M', 'X', 'J', 'V', 'S', 'D'])
              Expanded(child: Center(child: Text(d, style: AppTextStyles.label))),
          ]),
          const SizedBox(height: 6),
          GridView.count(
            crossAxisCount: 7,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            childAspectRatio: 0.9,
            children: [
              for (var i = 0; i < cells; i++) _dayCell(i - offset + 1, daysInMonth, byDay, today),
            ],
          ),
        ]),
      ),
      const SizedBox(height: 14),
      Text(fmtDay(selected).toUpperCase(), style: AppTextStyles.label),
      const SizedBox(height: 8),
      if (dayItems.isEmpty)
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 12),
          child: Text('Nada programado para este día.', style: AppTextStyles.bodyDim),
        ),
      for (final it in dayItems) Padding(padding: const EdgeInsets.only(bottom: 8), child: _row(it)),
    ]);
  }

  Widget _dayCell(int day, int daysInMonth, Map<String, List<_Item>> byDay, String today) {
    if (day < 1 || day > daysInMonth) return const SizedBox.shrink();
    final iso = isoOf(DateTime(month.year, month.month, day));
    final its = byDay[iso] ?? const <_Item>[];
    final isSel = iso == selected;
    final isToday = iso == today;
    final late = its.isNotEmpty && (daysLeft(iso) ?? 0) < 0;
    return Padding(
      padding: const EdgeInsets.all(2),
      child: Material(
        color: isSel ? AppColors.panel3 : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => setState(() => selected = iso),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: isToday ? AppColors.gold : Colors.transparent),
            ),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Text('$day',
                  style: AppTextStyles.subtitle.copyWith(
                      color: late ? AppColors.red : isSel ? AppColors.text : AppColors.textDim)),
              const SizedBox(height: 4),
              SizedBox(
                height: 7,
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  for (final it in its.take(3))
                    Container(
                      width: 6,
                      height: 6,
                      margin: const EdgeInsets.symmetric(horizontal: 1),
                      decoration: BoxDecoration(color: it.color, shape: BoxShape.circle),
                    ),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  // ---------- Lista ----------
  Widget _row(_Item it) {
    final dl = daysLeft(it.date);
    final color = dl == null
        ? AppColors.textFaint
        : dl < 0
            ? AppColors.red
            : dl <= 3
                ? AppColors.amber
                : AppColors.green;
    return AppCard(
      onTap: it.onTap,
      child: Row(children: [
        Container(width: 10, height: 10, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
              Pill(it.kind, it.color),
              Text(fmtDay(it.date), style: AppTextStyles.caption),
            ]),
            const SizedBox(height: 4),
            Text(it.title, style: AppTextStyles.subtitle, overflow: TextOverflow.ellipsis),
            Text(it.sub, style: AppTextStyles.caption, overflow: TextOverflow.ellipsis),
          ]),
        ),
        const SizedBox(width: 8),
        Text(dueLabel(dl), style: AppTextStyles.bodyDim.copyWith(color: color)),
      ]),
    );
  }
}

class _Item {
  final String date;
  final String title;
  final String sub;
  final String kind;
  final Color color;
  final VoidCallback onTap;
  _Item({
    required this.date,
    required this.title,
    required this.sub,
    required this.kind,
    required this.color,
    required this.onTap,
  });
}
