import '../../../core/database/enums.dart';

/// Parseur CSV RFC-4180 pur Dart (gère BOM UTF-8, guillemets échappés `""`,
/// séparateur `,` ou `;`, fins de ligne `\r\n` et `\n`).
abstract final class Rfc4180CsvParser {
  static List<List<String>> parse(String input) {
    var content = input;
    if (content.startsWith('\uFEFF')) {
      content = content.substring(1);
    }
    if (content.trim().isEmpty) return const <List<String>>[];

    final delimiter = _detectDelimiter(content);
    final rows = <List<String>>[];
    var currentRow = <String>[];
    final field = StringBuffer();
    var inQuotes = false;

    for (var i = 0; i < content.length; i++) {
      final ch = content[i];

      if (inQuotes) {
        if (ch == '"') {
          if (i + 1 < content.length && content[i + 1] == '"') {
            field.write('"');
            i++;
          } else {
            inQuotes = false;
          }
        } else {
          field.write(ch);
        }
      } else {
        if (ch == '"') {
          inQuotes = true;
        } else if (ch == delimiter) {
          currentRow.add(field.toString());
          field.clear();
        } else if (ch == '\r' || ch == '\n') {
          if (ch == '\r' && i + 1 < content.length && content[i + 1] == '\n') {
            i++;
          }
          currentRow.add(field.toString());
          field.clear();
          if (currentRow.any((cell) => cell.trim().isNotEmpty)) {
            rows.add(currentRow);
          }
          currentRow = <String>[];
        } else {
          field.write(ch);
        }
      }
    }

    if (field.isNotEmpty || currentRow.isNotEmpty) {
      currentRow.add(field.toString());
      if (currentRow.any((cell) => cell.trim().isNotEmpty)) {
        rows.add(currentRow);
      }
    }

    return rows;
  }

  static String _detectDelimiter(String content) {
    final firstLineEnd = content.indexOf('\n');
    final header = firstLineEnd == -1 ? content : content.substring(0, firstLineEnd);
    final commas = ','.allMatches(header).length;
    final semicolons = ';'.allMatches(header).length;
    return semicolons > commas ? ';' : ',';
  }
}

/// Normalisation, mappage bilingue (Strong / Hevy -> catalogue Fonte FR)
/// et inférence d'équipement / muscle pour les exercices personnalisés manquants.
abstract final class ExerciseNameMapper {
  /// Dictionnaire d'alias normalisés (anglais Strong/Hevy & variantes FR) -> slug Fonte.
  static const Map<String, String> aliasToSlug = <String, String>{
    // Pectoraux
    'bench press barbell': 'developpe-couche-barre',
    'barbell bench press': 'developpe-couche-barre',
    'flat barbell bench press': 'developpe-couche-barre',
    'incline bench press barbell': 'developpe-incline-barre',
    'barbell incline bench press': 'developpe-incline-barre',
    'decline bench press barbell': 'developpe-decline-barre',
    'close grip bench press barbell': 'developpe-couche-prise-serree',
    'bench press dumbbell': 'developpe-couche-halteres',
    'dumbbell bench press': 'developpe-couche-halteres',
    'incline bench press dumbbell': 'developpe-incline-halteres',
    'incline dumbbell press': 'developpe-incline-halteres',
    'dumbbell incline bench press': 'developpe-incline-halteres',
    'chest fly dumbbell': 'ecarte-couche-halteres',
    'pec deck machine': 'pec-deck-machine',
    'butterfly pec deck': 'pec-deck-machine',
    'cable crossover': 'ecarte-poulie-vis-a-vis-haute',
    'chest dip': 'dips-pectoraux',
    'dips': 'dips-pectoraux',
    'push up': 'pompes-classiques',

    // Dos
    'deadlift barbell': 'souleve-de-terre-conventionnel',
    'barbell deadlift': 'souleve-de-terre-conventionnel',
    'bent over row barbell': 'rowing-barre-pendlay',
    'pendlay row barbell': 'rowing-barre-pendlay',
    'barbell row': 'rowing-barre-pendlay',
    't bar row': 'rowing-barre-t-bar',
    'dumbbell row': 'rowing-haltere-unilateral',
    'one arm dumbbell row': 'rowing-haltere-unilateral',
    'bent over one arm row dumbbell': 'rowing-haltere-unilateral',
    'lat pulldown cable': 'tirage-vertical-prise-large',
    'lat pulldown': 'tirage-vertical-prise-large',
    'seated cable row': 'rowing-poulie-basse',
    'seated row cable': 'rowing-poulie-basse',
    'seated cable row v grip': 'rowing-poulie-basse',
    'pull up': 'tractions-pronation',
    'chin up': 'tractions-supination',
    'weighted pull up': 'tractions-lestees',

    // Jambes
    'squat barbell': 'squat-arriere-barre',
    'barbell squat': 'squat-arriere-barre',
    'back squat barbell': 'squat-arriere-barre',
    'front squat barbell': 'squat-avant-barre',
    'romanian deadlift barbell': 'souleve-de-terre-roumain',
    'barbell romanian deadlift': 'souleve-de-terre-roumain',
    'sumo deadlift barbell': 'souleve-de-terre-sumo',
    'hip thrust barbell': 'hip-thrust-barre',
    'bulgarian split squat dumbbell': 'squat-bulgare-halteres',
    'goblet squat dumbbell': 'squat-gobelet-haltere',
    'leg press machine': 'presse-a-cuisses',
    'leg press': 'presse-a-cuisses',
    'hack squat machine': 'hack-squat-machine',
    'leg extension machine': 'leg-extension-machine',
    'leg extension': 'leg-extension-machine',
    'lying leg curl machine': 'leg-curl-allonge-machine',
    'seated leg curl machine': 'leg-curl-assis-machine',
    'standing calf raise machine': 'mollets-debout-machine',
    'seated calf raise machine': 'mollets-assis-machine',

    // Épaules
    'overhead press barbell': 'developpe-militaire-barre',
    'military press barbell': 'developpe-militaire-barre',
    'standing military press': 'developpe-militaire-barre',
    'shoulder press dumbbell': 'developpe-epaules-halteres',
    'overhead press dumbbell': 'developpe-epaules-halteres',
    'arnold press dumbbell': 'developpe-arnold-halteres',
    'lateral raise dumbbell': 'elevations-laterales-halteres',
    'dumbbell lateral raise': 'elevations-laterales-halteres',
    'lateral raise cable': 'elevations-laterales-poulie',
    'rear delt fly dumbbell': 'oiseau-halteres',
    'face pull cable': 'face-pull-poulie',
    'face pull': 'face-pull-poulie',

    // Bras
    'bicep curl barbell': 'curl-barre-droite',
    'barbell curl': 'curl-barre-droite',
    'ez bar biceps curl': 'curl-barre-ez',
    'ez bar curl': 'curl-barre-ez',
    'preacher curl barbell': 'curl-pupitre-barre-ez',
    'skullcrusher barbell': 'barre-au-front-ez',
    'bicep curl dumbbell': 'curl-halteres-alternes',
    'hammer curl dumbbell': 'curl-marteau-halteres',
    'incline curl dumbbell': 'curl-incline-halteres',
    'triceps pushdown cable': 'extension-triceps-poulie-corde',
    'triceps rope pushdown': 'extension-triceps-poulie-corde',
    'tricep pushdown': 'extension-triceps-poulie-corde',
    'triceps dip': 'dips-triceps',

    // Abdos
    'plank': 'planche-ventrale',
    'side plank': 'planche-laterale',
    'hanging leg raise': 'releve-de-jambes-suspendu',
    'cable crunch': 'crunch-poulie-haute',
    'ab wheel': 'roue-abdominale',
    'crunch': 'crunch-au-sol',
  };

  /// Normalise un libellé : minuscules, suppression des accents et ponctuations.
  static String normalize(String raw) {
    const replacements = <String, String>{
      'à': 'a',
      'â': 'a',
      'ä': 'a',
      'é': 'e',
      'è': 'e',
      'ê': 'e',
      'ë': 'e',
      'î': 'i',
      'ï': 'i',
      'ô': 'o',
      'ö': 'o',
      'ù': 'u',
      'û': 'u',
      'ü': 'u',
      'ç': 'c',
      'œ': 'oe',
      'æ': 'ae',
    };

    final buffer = StringBuffer();
    for (final rune in raw.toLowerCase().runes) {
      final ch = String.fromCharCode(rune);
      final mapped = replacements[ch] ?? ch;
      if (RegExp(r'[a-z0-9]').hasMatch(mapped)) {
        buffer.write(mapped);
      } else {
        buffer.write(' ');
      }
    }
    return buffer.toString().trim().replaceAll(RegExp(r'\s+'), ' ');
  }

  /// Génère un slug ASCII kebab-case stable à partir d'un nom d'exercice.
  static String toSlug(String name) {
    final normalized = normalize(name);
    if (normalized.isEmpty) return 'exercice-perso';
    return normalized.replaceAll(' ', '-');
  }

  /// Infère l'équipement le plus probable à partir du nom d'un exercice inconnu.
  static EquipmentType inferEquipment(String name) {
    final norm = normalize(name);
    if (norm.contains('barbell') ||
        norm.contains('barre') ||
        norm.contains('ez bar') ||
        norm.contains('zercher') ||
        norm.contains('jefferson') ||
        norm.contains('landmine')) {
      return EquipmentType.barre;
    }
    if (norm.contains('dumbbell') ||
        norm.contains('haltere') ||
        norm.contains('kettlebell')) {
      return EquipmentType.halteres;
    }
    if (norm.contains('machine') ||
        norm.contains('cable') ||
        norm.contains('poulie') ||
        norm.contains('smith') ||
        norm.contains('belt squat') ||
        norm.contains('pendulum')) {
      return EquipmentType.machine;
    }
    if (norm.contains('bodyweight') ||
        norm.contains('poids du corps') ||
        norm.contains('pull up') ||
        norm.contains('push up') ||
        norm.contains('dip') ||
        norm.contains('plank') ||
        norm.contains('planche')) {
      return EquipmentType.poidsDuCorps;
    }
    return EquipmentType.machine;
  }

  /// Infère le groupe musculaire principal à partir du nom d'un exercice inconnu.
  static MuscleGroup inferMuscleGroup(String name) {
    final norm = normalize(name);
    if (norm.contains('squat') ||
        norm.contains('leg') ||
        norm.contains('calf') ||
        norm.contains('mollet') ||
        norm.contains('lunge') ||
        norm.contains('fente') ||
        norm.contains('hip thrust') ||
        norm.contains('glute') ||
        norm.contains('hamstring') ||
        norm.contains('quad') ||
        norm.contains('split')) {
      return MuscleGroup.jambes;
    }
    if (norm.contains('bench') ||
        norm.contains('chest') ||
        norm.contains('pec') ||
        norm.contains('couche') ||
        norm.contains('pompe')) {
      return MuscleGroup.pectoraux;
    }
    if (norm.contains('row') ||
        norm.contains('lat') ||
        norm.contains('pull') ||
        norm.contains('deadlift') ||
        norm.contains('souleve') ||
        norm.contains('tirage') ||
        norm.contains('traction') ||
        norm.contains('shrug') ||
        norm.contains('back')) {
      return MuscleGroup.dos;
    }
    if (norm.contains('shoulder') ||
        norm.contains('overhead') ||
        norm.contains('military') ||
        norm.contains('militaire') ||
        norm.contains('lateral') ||
        norm.contains('delt') ||
        norm.contains('epaule') ||
        norm.contains('oiseau')) {
      return MuscleGroup.epaules;
    }
    if (norm.contains('curl') ||
        norm.contains('bicep') ||
        norm.contains('tricep') ||
        norm.contains('skull') ||
        norm.contains('pushdown') ||
        norm.contains('bras')) {
      return MuscleGroup.bras;
    }
    if (norm.contains('ab') ||
        norm.contains('crunch') ||
        norm.contains('plank') ||
        norm.contains('planche') ||
        norm.contains('core') ||
        norm.contains('pallof') ||
        norm.contains('gainage')) {
      return MuscleGroup.abdos;
    }
    return MuscleGroup.jambes;
  }
}
