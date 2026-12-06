import '../core/utils.dart';

/// Video individual dentro de un proyecto mensual.
class Video {
  final String id;
  String title;
  String stage;
  String editor;
  String drive;
  String notes;
  String? batch; // id de la tanda a la que pertenece

  Video({
    required this.id,
    required this.title,
    required this.stage,
    this.editor = '',
    this.drive = '',
    this.notes = '',
    this.batch,
  });

  factory Video.fromJson(Map<String, dynamic> j) => Video(
        id: asStr(j['id'], newId()),
        title: asStr(j['title']),
        stage: asStr(j['stage'], 'todo'),
        editor: asStr(j['editor']),
        drive: asStr(j['drive']),
        notes: asStr(j['notes']),
        batch: j['batch'] == null || asStr(j['batch']).isEmpty ? null : asStr(j['batch']),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'stage': stage,
        'editor': editor,
        'drive': drive,
        'notes': notes,
        if (batch != null) 'batch': batch,
      };
}

/// Tanda (lote) de videos que se entregan juntos.
class Batch {
  final String id;
  String name;
  String due;
  String createdAt;

  Batch({required this.id, required this.name, this.due = '', String? createdAt})
      : createdAt = createdAt ?? todayIso();

  factory Batch.fromJson(Map<String, dynamic> j) => Batch(
        id: asStr(j['id'], newId()),
        name: asStr(j['name'], 'Tanda'),
        due: asStr(j['due']),
        createdAt: asStr(j['createdAt']),
      );

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'due': due, 'createdAt': createdAt};
}
