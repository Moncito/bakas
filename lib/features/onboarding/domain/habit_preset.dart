import 'package:bakas/core/theme/tokens.dart';

/// The starter habits offered on FirstHabit (prototype), in design order.
///
/// Names and hints are localized in the presentation layer. Colors use the
/// habit palette so a preset habit can be edited like any other; the
/// prototype's "Save money" (#1E8A3E) and "Sleep early" (#1D4ED8) have no
/// palette swatch, so they take the nearest one.
enum HabitPreset {
  move(HabitColor.coral),
  read(HabitColor.blue),
  journal(HabitColor.purple),
  water(HabitColor.teal),
  study(HabitColor.yellow),
  save(HabitColor.green),
  pray(HabitColor.pink),
  sleep(HabitColor.blue)
  ;

  const HabitPreset(this.color);

  final HabitColor color;

  /// Stored as the habit's icon key.
  String get icon => name;

  /// How many presets can be picked at once (prototype: "Pick up to three").
  static const int maxPicks = 3;
}
