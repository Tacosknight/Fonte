/// Groupes musculaires principaux utilisés dans le catalogue et les filtres.
enum MuscleGroup {
  pectoraux('Pectoraux'),
  dos('Dos'),
  jambes('Jambes'),
  epaules('Épaules'),
  bras('Bras'),
  abdos('Abdos');

  const MuscleGroup(this.labelFr);

  final String labelFr;
}

/// Catégories de matériel alignées sur les filtres de l'écran Exercices.
enum EquipmentType {
  barre('Barre'),
  halteres('Haltères'),
  machine('Machine'),
  poidsDuCorps('Poids du corps');

  const EquipmentType(this.labelFr);

  final String labelFr;
}

/// Type d'une série enregistrée pendant une séance.
enum WorkoutSetType {
  warmup('Échauffement', 'E'),
  normal('Normale', ''),
  dropset('Dropset', 'D');

  const WorkoutSetType(this.labelFr, this.badge);

  final String labelFr;
  final String badge;
}
