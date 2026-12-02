import 'package:flutter/foundation.dart';

import '../../core/constants.dart';

/// One trackable topic of the CAT syllabus.
///
/// [id] is stored in the database and in backups: **never rename or reuse an
/// id**. To retire a topic, leave it here (progress for unknown ids is kept
/// but not shown) or remove it from the list only after a migration.
@immutable
class SyllabusTopic {
  const SyllabusTopic(this.id, this.section, this.name);

  final String id;
  final CatSubject section;
  final String name;
}

/// The topics CAT preparation is usually organised around. This is a fixed
/// study checklist, not exam-year specific: CAT's pattern can change between
/// years, so topics are deliberately broad.
const List<SyllabusTopic> kSyllabus = [
  // Quantitative Aptitude
  SyllabusTopic('qa.number_systems', CatSubject.qa, 'Number systems'),
  SyllabusTopic('qa.percentages', CatSubject.qa, 'Percentages'),
  SyllabusTopic('qa.profit_loss', CatSubject.qa, 'Profit, loss and discount'),
  SyllabusTopic('qa.ratio', CatSubject.qa, 'Ratio, proportion and variation'),
  SyllabusTopic('qa.averages', CatSubject.qa, 'Averages, mixtures and alligation'),
  SyllabusTopic('qa.time_work', CatSubject.qa, 'Time and work'),
  SyllabusTopic('qa.tsd', CatSubject.qa, 'Time, speed and distance'),
  SyllabusTopic('qa.interest', CatSubject.qa, 'Simple and compound interest'),
  SyllabusTopic('qa.equations', CatSubject.qa, 'Linear and quadratic equations'),
  SyllabusTopic('qa.inequalities', CatSubject.qa, 'Inequalities and modulus'),
  SyllabusTopic('qa.functions', CatSubject.qa, 'Functions and graphs'),
  SyllabusTopic('qa.logs_surds', CatSubject.qa, 'Logarithms, surds and indices'),
  SyllabusTopic('qa.progressions', CatSubject.qa, 'Progressions and series'),
  SyllabusTopic('qa.triangles', CatSubject.qa, 'Triangles'),
  SyllabusTopic('qa.circles', CatSubject.qa, 'Circles'),
  SyllabusTopic('qa.polygons', CatSubject.qa, 'Polygons and quadrilaterals'),
  SyllabusTopic('qa.coordinate', CatSubject.qa, 'Coordinate geometry'),
  SyllabusTopic('qa.mensuration', CatSubject.qa, 'Mensuration'),
  SyllabusTopic('qa.pnc', CatSubject.qa, 'Permutation and combination'),
  SyllabusTopic('qa.probability', CatSubject.qa, 'Probability'),
  SyllabusTopic('qa.sets', CatSubject.qa, 'Set theory and Venn diagrams'),

  // Verbal Ability and Reading Comprehension
  SyllabusTopic('varc.rc_humanities', CatSubject.varc,
      'Reading comprehension: humanities and social science'),
  SyllabusTopic('varc.rc_science', CatSubject.varc,
      'Reading comprehension: science, economics and business'),
  SyllabusTopic('varc.rc_inference', CatSubject.varc,
      'Inference, tone and author\'s intent'),
  SyllabusTopic('varc.para_jumbles', CatSubject.varc, 'Para jumbles'),
  SyllabusTopic('varc.para_summary', CatSubject.varc, 'Para summary'),
  SyllabusTopic('varc.odd_one_out', CatSubject.varc, 'Odd sentence out'),
  SyllabusTopic('varc.vocabulary', CatSubject.varc, 'Vocabulary in context'),

  // Data Interpretation and Logical Reasoning
  SyllabusTopic('dilr.tables', CatSubject.dilr, 'Tables and data interpretation'),
  SyllabusTopic('dilr.charts', CatSubject.dilr, 'Bar, line and pie charts'),
  SyllabusTopic('dilr.caselets', CatSubject.dilr, 'Caselets'),
  SyllabusTopic('dilr.arrangements', CatSubject.dilr,
      'Linear and circular arrangements'),
  SyllabusTopic('dilr.selections', CatSubject.dilr, 'Selections and grouping'),
  SyllabusTopic('dilr.games', CatSubject.dilr, 'Games and tournaments'),
  SyllabusTopic('dilr.venn', CatSubject.dilr, 'Venn diagram sets'),
  SyllabusTopic('dilr.networks', CatSubject.dilr, 'Networks and routes'),
  SyllabusTopic('dilr.puzzles', CatSubject.dilr, 'Puzzles and binary logic'),
  SyllabusTopic('dilr.quant_sets', CatSubject.dilr, 'Quant-based sets'),
];

final Map<String, SyllabusTopic> kSyllabusById = {
  for (final t in kSyllabus) t.id: t,
};

List<SyllabusTopic> topicsFor(CatSubject section) =>
    [for (final t in kSyllabus) if (t.section == section) t];
