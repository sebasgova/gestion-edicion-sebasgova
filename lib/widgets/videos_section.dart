import 'package:flutter/material.dart';
import '../core/utils.dart';
import '../models/project.dart';
import '../models/video.dart';
import '../services/app_state.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import 'common.dart';
import 'fields.dart';

/// Videos y tandas de un proyecto mensual (ficha del proyecto).
class VideosSection extends StatelessWidget {
  final AppState state;
  final Project project;
  const VideosSection({super.key, required this.state, required this.project});

  Project get p => project;

  @override
  Widget build(BuildContext context) {
    if (!p.monthly && p.videos.isEmpty) {
      return AppCard(
        child: Row(children: [
          const Icon(Icons.video_library_outlined, color: AppColors.purple),
          const SizedBox(width: 14),
          const Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Videos y tandas', style: AppTextStyles.subtitle),
              Text('Activa el plan mensual para seguir cada video por etapa y agruparlos en tandas.',
                  style: AppTextStyles.caption),
            ]),
          ),
          TextButton(
            onPressed: () async {
              p.monthly = true;
              if (p.vidGoal <= 0) p.vidGoal = 8;
              await state.saveProject(p);
              if (context.mounted) toast(context, 'Plan mensual activado');
            },
            child: const Text('Activar'),
          ),
        ]),
      );
    }

    final done = state.monthlyDone(p);
    final goal = p.vidGoal > 0 ? p.vidGoal : p.videos.length;
    final loose = p.videos.where((v) => v.batch == null || !p.batches.any((b) => b.id == v.batch)).toList();

    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            const Text('Videos del plan', style: AppTextStyles.title),
            Wrap(spacing: 8, children: [
              OutlinedButton.icon(
                  onPressed: () => _batchDialog(context),
                  icon: const Icon(Icons.library_add_outlined, size: 18),
                  label: const Text('Tanda')),
              FilledButton.icon(
                  onPressed: () => _videoDialog(context),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Video')),
            ]),
          ],
        ),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: Text('$done de $goal videos entregados', style: AppTextStyles.bodyDim)),
          Text(goal == 0 ? '—' : '${(done / goal * 100).clamp(0, 100).round()}%', style: AppTextStyles.subtitle),
        ]),
        const SizedBox(height: 6),
        ThinBar(value: goal == 0 ? 0 : done / goal, color: AppColors.purple),
        const SizedBox(height: 8),
        if (p.videos.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 10),
            child: Text('Aún no hay videos. Crea una tanda para generar varios de una vez.',
                style: AppTextStyles.caption),
          ),
        for (final b in p.batches) ..._batchGroup(context, b),
        if (loose.isNotEmpty && p.batches.isNotEmpty) ...[
          const SizedBox(height: 10),
          const Text('SIN TANDA', style: AppTextStyles.label),
        ],
        for (final v in loose) _videoTile(context, v),
      ]),
    );
  }

  List<Widget> _batchGroup(BuildContext context, Batch b) {
    final vids = p.videos.where((v) => v.batch == b.id).toList();
    final bDone = vids.where((v) => v.stage == state.finalStageId).length;
    final dl = daysLeft(b.due);
    return [
      const SizedBox(height: 10),
      Row(children: [
        const Icon(Icons.folder_outlined, size: 18, color: AppColors.gold),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            '${b.name.toUpperCase()} · $bDone/${vids.length}'
            '${b.due.isEmpty ? '' : ' · ${fmtDay(b.due)} (${dueLabel(dl)})'}',
            style: AppTextStyles.label,
          ),
        ),
        PopupMenuButton<String>(
          tooltip: 'Opciones de la tanda',
          icon: const Icon(Icons.more_horiz, size: 20, color: AppColors.textDim),
          onSelected: (v) async {
            if (v == 'done') {
              for (final x in vids) {
                x.stage = state.finalStageId;
              }
              await state.saveProject(p);
              return;
            }
            final withVideos = v == 'delete-all';
            final ok = await confirmDialog(context,
                title: 'Eliminar ${b.name}',
                body: withVideos
                    ? 'Se eliminarán la tanda y sus ${vids.length} videos.'
                    : 'Se elimina la tanda; sus videos quedan sin tanda.');
            if (ok) await state.deleteBatch(p.id, b.id, withVideos: withVideos);
          },
          itemBuilder: (_) => const [
            PopupMenuItem(value: 'done', child: Text('Marcar todos como entregados')),
            PopupMenuItem(value: 'delete', child: Text('Eliminar tanda (conservar videos)')),
            PopupMenuItem(value: 'delete-all', child: Text('Eliminar tanda y sus videos')),
          ],
        ),
      ]),
      for (final v in vids) _videoTile(context, v),
    ];
  }

  Widget _videoTile(BuildContext context, Video v) {
    final st = state.stage(v.stage);
    return ListTile(
      contentPadding: EdgeInsets.zero,
      dense: true,
      onTap: () => _videoDialog(context, v),
      leading: Icon(
        v.stage == state.finalStageId ? Icons.check_circle : Icons.play_circle_outline,
        color: st.color,
      ),
      title: Text(v.title, style: AppTextStyles.subtitle),
      subtitle: Text('${st.name}${v.editor.isEmpty ? '' : ' · ${v.editor}'}', style: AppTextStyles.caption),
      trailing: PopupMenuButton<String>(
        tooltip: 'Mover a...',
        icon: const Icon(Icons.more_vert, size: 20, color: AppColors.textDim),
        onSelected: (s) async {
          if (s == '__delete') {
            final ok = await confirmDialog(context, title: 'Eliminar video', body: '¿Eliminar "${v.title}"?');
            if (ok) await state.deleteVideo(p.id, v.id);
          } else {
            await state.moveVideo(p.id, v.id, s);
          }
        },
        itemBuilder: (_) => [
          for (final s in state.stages)
            if (s.id != v.stage) PopupMenuItem(value: s.id, child: Text('Mover a ${s.name}')),
          const PopupMenuItem(value: '__delete', child: Text('Eliminar video')),
        ],
      ),
    );
  }

  Future<void> _videoDialog(BuildContext context, [Video? v]) async {
    final title = TextEditingController(text: v?.title ?? 'Video ${p.videos.length + 1}');
    final drive = TextEditingController(text: v?.drive ?? '');
    final notes = TextEditingController(text: v?.notes ?? '');
    var stage = v?.stage ?? state.firstStageId;
    var editor = v?.editor ?? '';
    var batch = v?.batch ?? (p.batches.isNotEmpty ? p.batches.last.id : '');
    final formKey = GlobalKey<FormState>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          backgroundColor: AppColors.panel,
          title: Text(v == null ? 'Nuevo video' : 'Editar video', style: AppTextStyles.title),
          content: SizedBox(
            width: 440,
            child: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  AppTextField(
                      controller: title,
                      label: 'Título',
                      validator: (x) => requiredText(x, 'Ponle un título al video')),
                  AppDropdown(
                      label: 'Etapa',
                      value: stage,
                      options: state.stages.map((s) => s.id).toList(),
                      labels: {for (final s in state.stages) s.id: s.name},
                      onChanged: (x) => setS(() => stage = x ?? stage)),
                  AppDropdown(
                      label: 'Editor',
                      value: editor,
                      options: ['', ...state.data.editors],
                      onChanged: (x) => setS(() => editor = x ?? '')),
                  if (p.batches.isNotEmpty)
                    AppDropdown(
                        label: 'Tanda',
                        value: batch,
                        options: ['', ...p.batches.map((b) => b.id)],
                        labels: {'': 'Sin tanda', for (final b in p.batches) b.id: b.name},
                        onChanged: (x) => setS(() => batch = x ?? '')),
                  AppTextField(controller: drive, label: 'Enlace / Drive'),
                  AppTextField(controller: notes, label: 'Notas', maxLines: 2),
                ]),
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
            FilledButton(
              onPressed: () {
                if (formKey.currentState!.validate()) Navigator.pop(ctx, true);
              },
              child: const Text('Guardar'),
            ),
          ],
        ),
      ),
    );
    if (ok == true) {
      await state.saveVideo(
        p.id,
        Video(
          id: v?.id ?? newId(),
          title: title.text.trim(),
          stage: stage,
          editor: editor,
          drive: drive.text.trim(),
          notes: notes.text.trim(),
          batch: batch.isEmpty ? null : batch,
        ),
      );
      if (context.mounted) toast(context, v == null ? 'Video agregado' : 'Video actualizado');
    }
    title.dispose();
    drive.dispose();
    notes.dispose();
  }

  Future<void> _batchDialog(BuildContext context) async {
    final name = TextEditingController(text: 'Tanda ${p.batches.length + 1}');
    final due = TextEditingController(text: plusDaysIso(7));
    final count = TextEditingController(text: '4');
    var editor = state.data.editors.isNotEmpty ? state.data.editors.first : '';
    final formKey = GlobalKey<FormState>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          backgroundColor: AppColors.panel,
          title: const Text('Nueva tanda', style: AppTextStyles.title),
          content: SizedBox(
            width: 440,
            child: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  AppTextField(controller: name, label: 'Nombre de la tanda'),
                  DateField(controller: due, label: 'Fecha de entrega de la tanda'),
                  AppTextField(
                    controller: count,
                    label: 'Cantidad de videos a crear',
                    keyboardType: TextInputType.number,
                    validator: (x) {
                      final n = int.tryParse(x ?? '');
                      return n == null || n < 0 || n > 60 ? 'Entre 0 y 60' : null;
                    },
                  ),
                  AppDropdown(
                      label: 'Editor asignado',
                      value: editor,
                      options: ['', ...state.data.editors],
                      onChanged: (x) => setS(() => editor = x ?? '')),
                ]),
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
            FilledButton(
              onPressed: () {
                if (formKey.currentState!.validate()) Navigator.pop(ctx, true);
              },
              child: const Text('Crear tanda'),
            ),
          ],
        ),
      ),
    );
    if (ok == true) {
      final n = int.tryParse(count.text) ?? 0;
      await state.addBatch(p.id, name.text, due.text, n, editor: editor);
      if (context.mounted) toast(context, 'Tanda creada con $n video(s)');
    }
    name.dispose();
    due.dispose();
    count.dispose();
  }
}
