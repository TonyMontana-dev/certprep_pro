import 'package:material_ui/material_ui.dart';

/// Light and dark themes generated from one seed colour with Material 3's
/// colour system, which pairs every container colour with a readable
/// foreground colour.
abstract final class AppTheme {
  static const Color _seed = Colors.teal;

  static final ThemeData light = _build(Brightness.light);
  static final ThemeData dark = _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final scheme = ColorScheme.fromSeed(
      seedColor: _seed,
      brightness: brightness,
    );
    return ThemeData(
      colorScheme: scheme,
      extensions: [AnswerColors.forBrightness(brightness, scheme)],
    );
  }
}

/// Colours for marking answers. Correct and incorrect answers are also marked
/// with an icon and text, so colour is never the only signal.
@immutable
final class AnswerColors extends ThemeExtension<AnswerColors> {
  const AnswerColors({
    required this.correctContainer,
    required this.onCorrectContainer,
    required this.incorrectContainer,
    required this.onIncorrectContainer,
  });

  factory AnswerColors.forBrightness(
    Brightness brightness,
    ColorScheme scheme,
  ) {
    final green = ColorScheme.fromSeed(
      seedColor: Colors.green,
      brightness: brightness,
    );
    return AnswerColors(
      correctContainer: green.primaryContainer,
      onCorrectContainer: green.onPrimaryContainer,
      incorrectContainer: scheme.errorContainer,
      onIncorrectContainer: scheme.onErrorContainer,
    );
  }

  final Color correctContainer;
  final Color onCorrectContainer;
  final Color incorrectContainer;
  final Color onIncorrectContainer;

  static AnswerColors of(BuildContext context) =>
      Theme.of(context).extension<AnswerColors>()!;

  @override
  AnswerColors copyWith({
    Color? correctContainer,
    Color? onCorrectContainer,
    Color? incorrectContainer,
    Color? onIncorrectContainer,
  }) => AnswerColors(
    correctContainer: correctContainer ?? this.correctContainer,
    onCorrectContainer: onCorrectContainer ?? this.onCorrectContainer,
    incorrectContainer: incorrectContainer ?? this.incorrectContainer,
    onIncorrectContainer: onIncorrectContainer ?? this.onIncorrectContainer,
  );

  @override
  AnswerColors lerp(AnswerColors? other, double t) {
    if (other == null) return this;
    return AnswerColors(
      correctContainer: Color.lerp(
        correctContainer,
        other.correctContainer,
        t,
      )!,
      onCorrectContainer: Color.lerp(
        onCorrectContainer,
        other.onCorrectContainer,
        t,
      )!,
      incorrectContainer: Color.lerp(
        incorrectContainer,
        other.incorrectContainer,
        t,
      )!,
      onIncorrectContainer: Color.lerp(
        onIncorrectContainer,
        other.onIncorrectContainer,
        t,
      )!,
    );
  }
}
