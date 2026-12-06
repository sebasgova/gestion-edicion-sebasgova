/// Inventario de funcionalidades del proyecto (se muestra en Ajustes y se
/// replica en el README). Mantener ambos sincronizados.
enum FeatureStatus { complete, inProgress, pending }

class Feature {
  final String name;
  final FeatureStatus status;
  final String evidence;
  const Feature(this.name, this.status, this.evidence);
}

const featureInventory = <Feature>[
  Feature('Gestión de clientes (crear, listar, buscar, editar, eliminar)', FeatureStatus.complete,
      'Pantalla Clientes'),
  Feature('Gestión de proyectos con tablero por etapa y lista', FeatureStatus.complete,
      'Pantalla Proyectos y ficha del proyecto'),
  Feature('Pipeline de ventas (mover etapas, motivo de pérdida, convertir en cliente)',
      FeatureStatus.complete, 'Pantalla Pipeline'),
  Feature('Tareas con prioridad, fecha, filtro y completar', FeatureStatus.complete,
      'Pantalla Pendientes'),
  Feature('Registro de pagos por proyecto y cuentas por cobrar', FeatureStatus.complete,
      'Ficha del proyecto y Finanzas'),
  Feature('Ingresos, gastos y saldo por cuenta (multimoneda COP/USD/EUR)', FeatureStatus.complete,
      'Pantalla Finanzas'),
  Feature('Agenda de entregas (proyectos + tareas)', FeatureStatus.complete, 'Pantalla Entregas'),
  Feature('Guardado local + exportar/cargar JSON compatible con la web', FeatureStatus.complete,
      'Pantalla Ajustes'),
  Feature('Gráficas de finanzas (tendencia mensual y dona por servicio)', FeatureStatus.complete,
      'Finanzas > Resumen'),
  Feature('Transferencias entre cuentas y comisiones automáticas', FeatureStatus.complete,
      'Finanzas > Transf. y Ajustes > Cuentas'),
  Feature('Videos y tandas de proyectos mensuales', FeatureStatus.complete,
      'Ficha del proyecto > Videos del plan'),
  Feature('Etapas y cuentas personalizables', FeatureStatus.complete, 'Ajustes > Etapas / Cuentas'),
  Feature('Arrastrar y soltar en tableros', FeatureStatus.complete,
      'Proyectos y Pipeline (mantener presionado)'),
  Feature('Calendario mensual de entregas', FeatureStatus.complete, 'Entregas > Calendario'),];

int get completeCount => featureInventory.where((f) => f.status == FeatureStatus.complete).length;

/// Porcentaje de funcionalidades completas sobre el alcance planificado.
int get progressPercent => (completeCount / featureInventory.length * 100).round();
