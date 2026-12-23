import 'package:drift/drift.dart';

import '../app_database.dart';
import '../enums.dart';

/// Définition immuable d'un exercice standard pré-chargé localement.
class SeedExercise {
  const SeedExercise({
    required this.slug,
    required this.name,
    required this.muscleGroup,
    required this.equipment,
    this.secondaryMuscleGroup,
  });

  final String slug;
  final String name;
  final MuscleGroup muscleGroup;
  final EquipmentType equipment;
  final MuscleGroup? secondaryMuscleGroup;

  ExercisesCompanion toCompanion() {
    return ExercisesCompanion.insert(
      slug: slug,
      name: name,
      muscleGroup: muscleGroup,
      secondaryMuscleGroup: Value(secondaryMuscleGroup),
      equipment: equipment,
      isCustom: const Value(false),
    );
  }
}

/// Catalogue local de 120 exercices standards en français
/// (20 par groupe musculaire, couvrant Barre, Haltères, Machine et Poids du corps).
const List<SeedExercise> defaultExercisesCatalog = <SeedExercise>[
  // ==================== PECTORAUX (20) ====================
  SeedExercise(
    slug: 'developpe-couche-barre',
    name: 'Développé couché barre',
    muscleGroup: MuscleGroup.pectoraux,
    secondaryMuscleGroup: MuscleGroup.bras,
    equipment: EquipmentType.barre,
  ),
  SeedExercise(
    slug: 'developpe-incline-barre',
    name: 'Développé incliné barre',
    muscleGroup: MuscleGroup.pectoraux,
    secondaryMuscleGroup: MuscleGroup.epaules,
    equipment: EquipmentType.barre,
  ),
  SeedExercise(
    slug: 'developpe-decline-barre',
    name: 'Développé décliné barre',
    muscleGroup: MuscleGroup.pectoraux,
    secondaryMuscleGroup: MuscleGroup.bras,
    equipment: EquipmentType.barre,
  ),
  SeedExercise(
    slug: 'developpe-couche-prise-serree',
    name: 'Développé couché prise serrée',
    muscleGroup: MuscleGroup.pectoraux,
    secondaryMuscleGroup: MuscleGroup.bras,
    equipment: EquipmentType.barre,
  ),
  SeedExercise(
    slug: 'developpe-couche-halteres',
    name: 'Développé couché haltères',
    muscleGroup: MuscleGroup.pectoraux,
    secondaryMuscleGroup: MuscleGroup.bras,
    equipment: EquipmentType.halteres,
  ),
  SeedExercise(
    slug: 'developpe-incline-halteres',
    name: 'Développé incliné haltères',
    muscleGroup: MuscleGroup.pectoraux,
    secondaryMuscleGroup: MuscleGroup.epaules,
    equipment: EquipmentType.halteres,
  ),
  SeedExercise(
    slug: 'developpe-decline-halteres',
    name: 'Développé décliné haltères',
    muscleGroup: MuscleGroup.pectoraux,
    secondaryMuscleGroup: MuscleGroup.bras,
    equipment: EquipmentType.halteres,
  ),
  SeedExercise(
    slug: 'ecarte-couche-halteres',
    name: 'Écarté couché haltères',
    muscleGroup: MuscleGroup.pectoraux,
    equipment: EquipmentType.halteres,
  ),
  SeedExercise(
    slug: 'ecarte-incline-halteres',
    name: 'Écarté incliné haltères',
    muscleGroup: MuscleGroup.pectoraux,
    equipment: EquipmentType.halteres,
  ),
  SeedExercise(
    slug: 'pull-over-haltere',
    name: 'Pull-over haltère',
    muscleGroup: MuscleGroup.pectoraux,
    secondaryMuscleGroup: MuscleGroup.dos,
    equipment: EquipmentType.halteres,
  ),
  SeedExercise(
    slug: 'developpe-convergent-machine',
    name: 'Développé convergent machine',
    muscleGroup: MuscleGroup.pectoraux,
    secondaryMuscleGroup: MuscleGroup.bras,
    equipment: EquipmentType.machine,
  ),
  SeedExercise(
    slug: 'developpe-incline-machine',
    name: 'Développé incliné machine',
    muscleGroup: MuscleGroup.pectoraux,
    secondaryMuscleGroup: MuscleGroup.epaules,
    equipment: EquipmentType.machine,
  ),
  SeedExercise(
    slug: 'pec-deck-machine',
    name: 'Pec deck machine',
    muscleGroup: MuscleGroup.pectoraux,
    equipment: EquipmentType.machine,
  ),
  SeedExercise(
    slug: 'ecarte-poulie-vis-a-vis-haute',
    name: 'Écarté poulie vis-à-vis haute',
    muscleGroup: MuscleGroup.pectoraux,
    equipment: EquipmentType.machine,
  ),
  SeedExercise(
    slug: 'ecarte-poulie-vis-a-vis-basse',
    name: 'Écarté poulie vis-à-vis basse',
    muscleGroup: MuscleGroup.pectoraux,
    equipment: EquipmentType.machine,
  ),
  SeedExercise(
    slug: 'developpe-couche-smith-machine',
    name: 'Développé couché Smith machine',
    muscleGroup: MuscleGroup.pectoraux,
    secondaryMuscleGroup: MuscleGroup.bras,
    equipment: EquipmentType.machine,
  ),
  SeedExercise(
    slug: 'dips-pectoraux',
    name: 'Dips pectoraux',
    muscleGroup: MuscleGroup.pectoraux,
    secondaryMuscleGroup: MuscleGroup.bras,
    equipment: EquipmentType.poidsDuCorps,
  ),
  SeedExercise(
    slug: 'pompes-classiques',
    name: 'Pompes classiques',
    muscleGroup: MuscleGroup.pectoraux,
    secondaryMuscleGroup: MuscleGroup.bras,
    equipment: EquipmentType.poidsDuCorps,
  ),
  SeedExercise(
    slug: 'pompes-inclinees',
    name: 'Pompes inclinées',
    muscleGroup: MuscleGroup.pectoraux,
    equipment: EquipmentType.poidsDuCorps,
  ),
  SeedExercise(
    slug: 'pompes-declinees',
    name: 'Pompes déclinées',
    muscleGroup: MuscleGroup.pectoraux,
    secondaryMuscleGroup: MuscleGroup.epaules,
    equipment: EquipmentType.poidsDuCorps,
  ),

  // ==================== DOS (20) ====================
  SeedExercise(
    slug: 'souleve-de-terre-conventionnel',
    name: 'Soulevé de terre conventionnel',
    muscleGroup: MuscleGroup.dos,
    secondaryMuscleGroup: MuscleGroup.jambes,
    equipment: EquipmentType.barre,
  ),
  SeedExercise(
    slug: 'rowing-barre-pendlay',
    name: 'Rowing barre Pendlay',
    muscleGroup: MuscleGroup.dos,
    secondaryMuscleGroup: MuscleGroup.bras,
    equipment: EquipmentType.barre,
  ),
  SeedExercise(
    slug: 'rowing-barre-yates',
    name: 'Rowing barre Yates',
    muscleGroup: MuscleGroup.dos,
    secondaryMuscleGroup: MuscleGroup.bras,
    equipment: EquipmentType.barre,
  ),
  SeedExercise(
    slug: 'rowing-barre-t-bar',
    name: 'Rowing barre T-Bar',
    muscleGroup: MuscleGroup.dos,
    secondaryMuscleGroup: MuscleGroup.bras,
    equipment: EquipmentType.barre,
  ),
  SeedExercise(
    slug: 'rack-pull-barre',
    name: 'Rack pull barre',
    muscleGroup: MuscleGroup.dos,
    secondaryMuscleGroup: MuscleGroup.jambes,
    equipment: EquipmentType.barre,
  ),
  SeedExercise(
    slug: 'shrugs-barre',
    name: 'Shrugs barre',
    muscleGroup: MuscleGroup.dos,
    equipment: EquipmentType.barre,
  ),
  SeedExercise(
    slug: 'rowing-haltere-unilateral',
    name: 'Rowing haltère unilatéral',
    muscleGroup: MuscleGroup.dos,
    secondaryMuscleGroup: MuscleGroup.bras,
    equipment: EquipmentType.halteres,
  ),
  SeedExercise(
    slug: 'rowing-buste-penche-halteres',
    name: 'Rowing buste penché haltères',
    muscleGroup: MuscleGroup.dos,
    secondaryMuscleGroup: MuscleGroup.bras,
    equipment: EquipmentType.halteres,
  ),
  SeedExercise(
    slug: 'rowing-poitrine-appuyee-halteres',
    name: 'Rowing poitrine appuyée haltères',
    muscleGroup: MuscleGroup.dos,
    equipment: EquipmentType.halteres,
  ),
  SeedExercise(
    slug: 'shrugs-halteres',
    name: 'Shrugs haltères',
    muscleGroup: MuscleGroup.dos,
    equipment: EquipmentType.halteres,
  ),
  SeedExercise(
    slug: 'tirage-vertical-prise-large',
    name: 'Tirage vertical prise large',
    muscleGroup: MuscleGroup.dos,
    secondaryMuscleGroup: MuscleGroup.bras,
    equipment: EquipmentType.machine,
  ),
  SeedExercise(
    slug: 'tirage-vertical-prise-serree',
    name: 'Tirage vertical prise serrée',
    muscleGroup: MuscleGroup.dos,
    secondaryMuscleGroup: MuscleGroup.bras,
    equipment: EquipmentType.machine,
  ),
  SeedExercise(
    slug: 'rowing-poulie-basse',
    name: 'Rowing poulie basse',
    muscleGroup: MuscleGroup.dos,
    secondaryMuscleGroup: MuscleGroup.bras,
    equipment: EquipmentType.machine,
  ),
  SeedExercise(
    slug: 'pull-over-poulie-haute',
    name: 'Pull-over poulie haute',
    muscleGroup: MuscleGroup.dos,
    equipment: EquipmentType.machine,
  ),
  SeedExercise(
    slug: 'rowing-machine-convergente',
    name: 'Rowing machine convergente',
    muscleGroup: MuscleGroup.dos,
    secondaryMuscleGroup: MuscleGroup.bras,
    equipment: EquipmentType.machine,
  ),
  SeedExercise(
    slug: 'tractions-pronation',
    name: 'Tractions pronation',
    muscleGroup: MuscleGroup.dos,
    secondaryMuscleGroup: MuscleGroup.bras,
    equipment: EquipmentType.poidsDuCorps,
  ),
  SeedExercise(
    slug: 'tractions-supination',
    name: 'Tractions supination',
    muscleGroup: MuscleGroup.dos,
    secondaryMuscleGroup: MuscleGroup.bras,
    equipment: EquipmentType.poidsDuCorps,
  ),
  SeedExercise(
    slug: 'tractions-prise-neutre',
    name: 'Tractions prise neutre',
    muscleGroup: MuscleGroup.dos,
    secondaryMuscleGroup: MuscleGroup.bras,
    equipment: EquipmentType.poidsDuCorps,
  ),
  SeedExercise(
    slug: 'tractions-lestees',
    name: 'Tractions lestées',
    muscleGroup: MuscleGroup.dos,
    secondaryMuscleGroup: MuscleGroup.bras,
    equipment: EquipmentType.poidsDuCorps,
  ),
  SeedExercise(
    slug: 'tractions-australiennes',
    name: 'Tractions australiennes',
    muscleGroup: MuscleGroup.dos,
    equipment: EquipmentType.poidsDuCorps,
  ),

  // ==================== JAMBES (20) ====================
  SeedExercise(
    slug: 'squat-arriere-barre',
    name: 'Squat arrière barre',
    muscleGroup: MuscleGroup.jambes,
    equipment: EquipmentType.barre,
  ),
  SeedExercise(
    slug: 'squat-avant-barre',
    name: 'Squat avant barre',
    muscleGroup: MuscleGroup.jambes,
    equipment: EquipmentType.barre,
  ),
  SeedExercise(
    slug: 'souleve-de-terre-roumain',
    name: 'Soulevé de terre roumain',
    muscleGroup: MuscleGroup.jambes,
    secondaryMuscleGroup: MuscleGroup.dos,
    equipment: EquipmentType.barre,
  ),
  SeedExercise(
    slug: 'souleve-de-terre-sumo',
    name: 'Soulevé de terre sumo',
    muscleGroup: MuscleGroup.jambes,
    secondaryMuscleGroup: MuscleGroup.dos,
    equipment: EquipmentType.barre,
  ),
  SeedExercise(
    slug: 'hip-thrust-barre',
    name: 'Hip thrust barre',
    muscleGroup: MuscleGroup.jambes,
    equipment: EquipmentType.barre,
  ),
  SeedExercise(
    slug: 'fentes-arriere-barre',
    name: 'Fentes arrière barre',
    muscleGroup: MuscleGroup.jambes,
    equipment: EquipmentType.barre,
  ),
  SeedExercise(
    slug: 'good-morning-barre',
    name: 'Good morning barre',
    muscleGroup: MuscleGroup.jambes,
    secondaryMuscleGroup: MuscleGroup.dos,
    equipment: EquipmentType.barre,
  ),
  SeedExercise(
    slug: 'squat-gobelet-haltere',
    name: 'Squat gobelet haltère',
    muscleGroup: MuscleGroup.jambes,
    equipment: EquipmentType.halteres,
  ),
  SeedExercise(
    slug: 'squat-bulgare-halteres',
    name: 'Squat bulgare haltères',
    muscleGroup: MuscleGroup.jambes,
    equipment: EquipmentType.halteres,
  ),
  SeedExercise(
    slug: 'fentes-marchees-halteres',
    name: 'Fentes marchées haltères',
    muscleGroup: MuscleGroup.jambes,
    equipment: EquipmentType.halteres,
  ),
  SeedExercise(
    slug: 'souleve-de-terre-roumain-halteres',
    name: 'Soulevé de terre roumain haltères',
    muscleGroup: MuscleGroup.jambes,
    equipment: EquipmentType.halteres,
  ),
  SeedExercise(
    slug: 'presse-a-cuisses',
    name: 'Presse à cuisses',
    muscleGroup: MuscleGroup.jambes,
    equipment: EquipmentType.machine,
  ),
  SeedExercise(
    slug: 'hack-squat-machine',
    name: 'Hack squat machine',
    muscleGroup: MuscleGroup.jambes,
    equipment: EquipmentType.machine,
  ),
  SeedExercise(
    slug: 'leg-extension-machine',
    name: 'Leg extension machine',
    muscleGroup: MuscleGroup.jambes,
    equipment: EquipmentType.machine,
  ),
  SeedExercise(
    slug: 'leg-curl-allonge-machine',
    name: 'Leg curl allongé machine',
    muscleGroup: MuscleGroup.jambes,
    equipment: EquipmentType.machine,
  ),
  SeedExercise(
    slug: 'leg-curl-assis-machine',
    name: 'Leg curl assis machine',
    muscleGroup: MuscleGroup.jambes,
    equipment: EquipmentType.machine,
  ),
  SeedExercise(
    slug: 'mollets-debout-machine',
    name: 'Mollets debout machine',
    muscleGroup: MuscleGroup.jambes,
    equipment: EquipmentType.machine,
  ),
  SeedExercise(
    slug: 'mollets-assis-machine',
    name: 'Mollets assis machine',
    muscleGroup: MuscleGroup.jambes,
    equipment: EquipmentType.machine,
  ),
  SeedExercise(
    slug: 'pistol-squat',
    name: 'Pistol squat',
    muscleGroup: MuscleGroup.jambes,
    equipment: EquipmentType.poidsDuCorps,
  ),
  SeedExercise(
    slug: 'nordic-hamstring-curl',
    name: 'Nordic hamstring curl',
    muscleGroup: MuscleGroup.jambes,
    equipment: EquipmentType.poidsDuCorps,
  ),

  // ==================== ÉPAULES (20) ====================
  SeedExercise(
    slug: 'developpe-militaire-barre',
    name: 'Développé militaire barre',
    muscleGroup: MuscleGroup.epaules,
    secondaryMuscleGroup: MuscleGroup.bras,
    equipment: EquipmentType.barre,
  ),
  SeedExercise(
    slug: 'developpe-militaire-assis-barre',
    name: 'Développé militaire assis barre',
    muscleGroup: MuscleGroup.epaules,
    secondaryMuscleGroup: MuscleGroup.bras,
    equipment: EquipmentType.barre,
  ),
  SeedExercise(
    slug: 'push-press-barre',
    name: 'Push press barre',
    muscleGroup: MuscleGroup.epaules,
    secondaryMuscleGroup: MuscleGroup.jambes,
    equipment: EquipmentType.barre,
  ),
  SeedExercise(
    slug: 'tirage-menton-barre',
    name: 'Tirage menton barre',
    muscleGroup: MuscleGroup.epaules,
    secondaryMuscleGroup: MuscleGroup.dos,
    equipment: EquipmentType.barre,
  ),
  SeedExercise(
    slug: 'developpe-epaules-halteres',
    name: 'Développé épaules haltères',
    muscleGroup: MuscleGroup.epaules,
    secondaryMuscleGroup: MuscleGroup.bras,
    equipment: EquipmentType.halteres,
  ),
  SeedExercise(
    slug: 'developpe-arnold-halteres',
    name: 'Développé Arnold haltères',
    muscleGroup: MuscleGroup.epaules,
    secondaryMuscleGroup: MuscleGroup.bras,
    equipment: EquipmentType.halteres,
  ),
  SeedExercise(
    slug: 'elevations-laterales-halteres',
    name: 'Élévations latérales haltères',
    muscleGroup: MuscleGroup.epaules,
    equipment: EquipmentType.halteres,
  ),
  SeedExercise(
    slug: 'elevations-frontales-halteres',
    name: 'Élévations frontales haltères',
    muscleGroup: MuscleGroup.epaules,
    equipment: EquipmentType.halteres,
  ),
  SeedExercise(
    slug: 'oiseau-halteres',
    name: 'Oiseau haltères',
    muscleGroup: MuscleGroup.epaules,
    secondaryMuscleGroup: MuscleGroup.dos,
    equipment: EquipmentType.halteres,
  ),
  SeedExercise(
    slug: 'oiseau-banc-incline-halteres',
    name: 'Oiseau banc incliné haltères',
    muscleGroup: MuscleGroup.epaules,
    secondaryMuscleGroup: MuscleGroup.dos,
    equipment: EquipmentType.halteres,
  ),
  SeedExercise(
    slug: 'tirage-menton-halteres',
    name: 'Tirage menton haltères',
    muscleGroup: MuscleGroup.epaules,
    equipment: EquipmentType.halteres,
  ),
  SeedExercise(
    slug: 'developpe-epaules-machine',
    name: 'Développé épaules machine',
    muscleGroup: MuscleGroup.epaules,
    secondaryMuscleGroup: MuscleGroup.bras,
    equipment: EquipmentType.machine,
  ),
  SeedExercise(
    slug: 'elevations-laterales-poulie',
    name: 'Élévations latérales poulie',
    muscleGroup: MuscleGroup.epaules,
    equipment: EquipmentType.machine,
  ),
  SeedExercise(
    slug: 'elevations-laterales-machine',
    name: 'Élévations latérales machine',
    muscleGroup: MuscleGroup.epaules,
    equipment: EquipmentType.machine,
  ),
  SeedExercise(
    slug: 'face-pull-poulie',
    name: 'Face pull poulie',
    muscleGroup: MuscleGroup.epaules,
    secondaryMuscleGroup: MuscleGroup.dos,
    equipment: EquipmentType.machine,
  ),
  SeedExercise(
    slug: 'oiseau-poulie-haute',
    name: 'Oiseau poulie haute',
    muscleGroup: MuscleGroup.epaules,
    equipment: EquipmentType.machine,
  ),
  SeedExercise(
    slug: 'pec-deck-inverse-machine',
    name: 'Pec deck inversé machine',
    muscleGroup: MuscleGroup.epaules,
    equipment: EquipmentType.machine,
  ),
  SeedExercise(
    slug: 'pompes-piquees',
    name: 'Pompes piquées',
    muscleGroup: MuscleGroup.epaules,
    secondaryMuscleGroup: MuscleGroup.bras,
    equipment: EquipmentType.poidsDuCorps,
  ),
  SeedExercise(
    slug: 'pompes-poirier',
    name: 'Pompes poirier',
    muscleGroup: MuscleGroup.epaules,
    secondaryMuscleGroup: MuscleGroup.bras,
    equipment: EquipmentType.poidsDuCorps,
  ),
  SeedExercise(
    slug: 'maintien-poirier-au-mur',
    name: 'Maintien poirier au mur',
    muscleGroup: MuscleGroup.epaules,
    equipment: EquipmentType.poidsDuCorps,
  ),

  // ==================== BRAS (20) ====================
  SeedExercise(
    slug: 'curl-barre-droite',
    name: 'Curl barre droite',
    muscleGroup: MuscleGroup.bras,
    equipment: EquipmentType.barre,
  ),
  SeedExercise(
    slug: 'curl-barre-ez',
    name: 'Curl barre EZ',
    muscleGroup: MuscleGroup.bras,
    equipment: EquipmentType.barre,
  ),
  SeedExercise(
    slug: 'curl-pupitre-barre-ez',
    name: 'Curl pupitre barre EZ',
    muscleGroup: MuscleGroup.bras,
    equipment: EquipmentType.barre,
  ),
  SeedExercise(
    slug: 'curl-prise-pronation-barre',
    name: 'Curl prise pronation barre',
    muscleGroup: MuscleGroup.bras,
    equipment: EquipmentType.barre,
  ),
  SeedExercise(
    slug: 'barre-au-front-ez',
    name: 'Barre au front EZ',
    muscleGroup: MuscleGroup.bras,
    equipment: EquipmentType.barre,
  ),
  SeedExercise(
    slug: 'curl-halteres-alternes',
    name: 'Curl haltères alternés',
    muscleGroup: MuscleGroup.bras,
    equipment: EquipmentType.halteres,
  ),
  SeedExercise(
    slug: 'curl-marteau-halteres',
    name: 'Curl marteau haltères',
    muscleGroup: MuscleGroup.bras,
    equipment: EquipmentType.halteres,
  ),
  SeedExercise(
    slug: 'curl-incline-halteres',
    name: 'Curl incliné haltères',
    muscleGroup: MuscleGroup.bras,
    equipment: EquipmentType.halteres,
  ),
  SeedExercise(
    slug: 'curl-concentre-haltere',
    name: 'Curl concentré haltère',
    muscleGroup: MuscleGroup.bras,
    equipment: EquipmentType.halteres,
  ),
  SeedExercise(
    slug: 'extension-triceps-nuque-haltere',
    name: 'Extension triceps nuque haltère',
    muscleGroup: MuscleGroup.bras,
    equipment: EquipmentType.halteres,
  ),
  SeedExercise(
    slug: 'kickback-triceps-haltere',
    name: 'Kickback triceps haltère',
    muscleGroup: MuscleGroup.bras,
    equipment: EquipmentType.halteres,
  ),
  SeedExercise(
    slug: 'curl-poulie-basse',
    name: 'Curl poulie basse',
    muscleGroup: MuscleGroup.bras,
    equipment: EquipmentType.machine,
  ),
  SeedExercise(
    slug: 'curl-marteau-poulie-corde',
    name: 'Curl marteau poulie corde',
    muscleGroup: MuscleGroup.bras,
    equipment: EquipmentType.machine,
  ),
  SeedExercise(
    slug: 'curl-pupitre-machine',
    name: 'Curl pupitre machine',
    muscleGroup: MuscleGroup.bras,
    equipment: EquipmentType.machine,
  ),
  SeedExercise(
    slug: 'extension-triceps-poulie-corde',
    name: 'Extension triceps poulie corde',
    muscleGroup: MuscleGroup.bras,
    equipment: EquipmentType.machine,
  ),
  SeedExercise(
    slug: 'extension-triceps-poulie-barre',
    name: 'Extension triceps poulie barre',
    muscleGroup: MuscleGroup.bras,
    equipment: EquipmentType.machine,
  ),
  SeedExercise(
    slug: 'extension-triceps-au-dessus-poulie',
    name: 'Extension triceps au-dessus poulie',
    muscleGroup: MuscleGroup.bras,
    equipment: EquipmentType.machine,
  ),
  SeedExercise(
    slug: 'dips-triceps',
    name: 'Dips triceps',
    muscleGroup: MuscleGroup.bras,
    secondaryMuscleGroup: MuscleGroup.pectoraux,
    equipment: EquipmentType.poidsDuCorps,
  ),
  SeedExercise(
    slug: 'pompes-diamant',
    name: 'Pompes diamant',
    muscleGroup: MuscleGroup.bras,
    secondaryMuscleGroup: MuscleGroup.pectoraux,
    equipment: EquipmentType.poidsDuCorps,
  ),
  SeedExercise(
    slug: 'extension-triceps-poids-du-corps',
    name: 'Extension triceps au poids du corps',
    muscleGroup: MuscleGroup.bras,
    equipment: EquipmentType.poidsDuCorps,
  ),

  // ==================== ABDOS (20) ====================
  SeedExercise(
    slug: 'rollout-a-la-barre',
    name: 'Rollout à la barre',
    muscleGroup: MuscleGroup.abdos,
    equipment: EquipmentType.barre,
  ),
  SeedExercise(
    slug: 'rotation-landmine-barre',
    name: 'Rotation landmine barre',
    muscleGroup: MuscleGroup.abdos,
    equipment: EquipmentType.barre,
  ),
  SeedExercise(
    slug: 'crunch-leste-haltere',
    name: 'Crunch lesté haltère',
    muscleGroup: MuscleGroup.abdos,
    equipment: EquipmentType.halteres,
  ),
  SeedExercise(
    slug: 'rotation-russe-haltere',
    name: 'Rotation russe haltère',
    muscleGroup: MuscleGroup.abdos,
    equipment: EquipmentType.halteres,
  ),
  SeedExercise(
    slug: 'flexion-laterale-haltere',
    name: 'Flexion latérale haltère',
    muscleGroup: MuscleGroup.abdos,
    equipment: EquipmentType.halteres,
  ),
  SeedExercise(
    slug: 'marche-du-fermier-unilaterale',
    name: 'Marche du fermier unilatérale',
    muscleGroup: MuscleGroup.abdos,
    equipment: EquipmentType.halteres,
  ),
  SeedExercise(
    slug: 'crunch-poulie-haute',
    name: 'Crunch poulie haute',
    muscleGroup: MuscleGroup.abdos,
    equipment: EquipmentType.machine,
  ),
  SeedExercise(
    slug: 'pallof-press-poulie',
    name: 'Pallof press poulie',
    muscleGroup: MuscleGroup.abdos,
    equipment: EquipmentType.machine,
  ),
  SeedExercise(
    slug: 'bucheron-poulie',
    name: 'Bûcheron poulie',
    muscleGroup: MuscleGroup.abdos,
    equipment: EquipmentType.machine,
  ),
  SeedExercise(
    slug: 'crunch-machine',
    name: 'Crunch machine',
    muscleGroup: MuscleGroup.abdos,
    equipment: EquipmentType.machine,
  ),
  SeedExercise(
    slug: 'rotation-du-tronc-machine',
    name: 'Rotation du tronc machine',
    muscleGroup: MuscleGroup.abdos,
    equipment: EquipmentType.machine,
  ),
  SeedExercise(
    slug: 'planche-ventrale',
    name: 'Planche ventrale',
    muscleGroup: MuscleGroup.abdos,
    equipment: EquipmentType.poidsDuCorps,
  ),
  SeedExercise(
    slug: 'planche-laterale',
    name: 'Planche latérale',
    muscleGroup: MuscleGroup.abdos,
    equipment: EquipmentType.poidsDuCorps,
  ),
  SeedExercise(
    slug: 'releve-de-jambes-suspendu',
    name: 'Relevé de jambes suspendu',
    muscleGroup: MuscleGroup.abdos,
    equipment: EquipmentType.poidsDuCorps,
  ),
  SeedExercise(
    slug: 'releve-de-genoux-suspendu',
    name: 'Relevé de genoux suspendu',
    muscleGroup: MuscleGroup.abdos,
    equipment: EquipmentType.poidsDuCorps,
  ),
  SeedExercise(
    slug: 'crunch-au-sol',
    name: 'Crunch au sol',
    muscleGroup: MuscleGroup.abdos,
    equipment: EquipmentType.poidsDuCorps,
  ),
  SeedExercise(
    slug: 'crunch-bicyclette',
    name: 'Crunch bicyclette',
    muscleGroup: MuscleGroup.abdos,
    equipment: EquipmentType.poidsDuCorps,
  ),
  SeedExercise(
    slug: 'dead-bug',
    name: 'Dead bug',
    muscleGroup: MuscleGroup.abdos,
    equipment: EquipmentType.poidsDuCorps,
  ),
  SeedExercise(
    slug: 'gainage-hollow-body',
    name: 'Gainage hollow body',
    muscleGroup: MuscleGroup.abdos,
    equipment: EquipmentType.poidsDuCorps,
  ),
  SeedExercise(
    slug: 'roue-abdominale',
    name: 'Roue abdominale',
    muscleGroup: MuscleGroup.abdos,
    equipment: EquipmentType.poidsDuCorps,
  ),
];

/// Insère de manière atomique et idempotente les 120 exercices standards en français.
Future<void> seedDefaultExercises(AppDatabase db) async {
  await db.batch((batch) {
    batch.insertAll(
      db.exercises,
      defaultExercisesCatalog.map((e) => e.toCompanion()).toList(growable: false),
      mode: InsertMode.insertOrIgnore,
    );
  });
}
