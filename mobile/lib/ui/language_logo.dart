import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Programlama dilinin logosu (assets/lang; Simple Icons). Adlar GitHub'ın dil adlarıdır.
/// Logosu olmayan dil ("Diğer", C# gibi) renkli nokta alır. Logo süstür: dilin adı hep yanında yazar.
class LanguageLogo extends StatelessWidget {
  const LanguageLogo(this.name, {super.key, this.size = 18});
  final String name;
  final double size;

  /// GitHub dil adı -> (dosya, marka rengi).
  static const logos = {
    'Python': ('python', Color(0xFF3776AB)),
    'TypeScript': ('typescript', Color(0xFF3178C6)),
    'JavaScript': ('javascript', Color(0xFFF7DF1E)),
    'Dart': ('dart', Color(0xFF0175C2)),
    'Go': ('go', Color(0xFF00ADD8)),
    'Shell': ('gnubash', Color(0xFF4EAA25)),
    'HTML': ('html5', Color(0xFFE34F26)),
    'CSS': ('css', Color(0xFF663399)),
    'SCSS': ('sass', Color(0xFFCC6699)),
    'Sass': ('sass', Color(0xFFCC6699)),
    'C': ('c', Color(0xFFA8B9CC)),
    'C++': ('cplusplus', Color(0xFF00599C)),
    'Java': ('openjdk', Color(0xFFE76F00)), // logo siyah; Java'nın turuncusu
    'Kotlin': ('kotlin', Color(0xFF7F52FF)),
    'Swift': ('swift', Color(0xFFF05138)),
    'PHP': ('php', Color(0xFF777BB4)),
    'Ruby': ('ruby', Color(0xFFCC342D)),
    'Rust': ('rust', Color(0xFFDEA584)), // logo siyah; GitHub'daki dil rengi
    'Vue': ('vuedotjs', Color(0xFF4FC08D)),
    'Svelte': ('svelte', Color(0xFFFF3E00)),
    'Astro': ('astro', Color(0xFFBC52EE)),
    'Jupyter Notebook': ('jupyter', Color(0xFFF37626)),
    'Vim Script': ('vim', Color(0xFF019733)),
    'Markdown': ('markdown', Color(0xFF808080)),
    'Dockerfile': ('docker', Color(0xFF2496ED)),
    'R': ('r', Color(0xFF276DC3)),
    'Lua': ('lua', Color(0xFF5B5BD6)),
    'Scala': ('scala', Color(0xFFDC322F)),
    'Haskell': ('haskell', Color(0xFF5D4F85)),
    'Elixir': ('elixir', Color(0xFF8847B9)),
    'Perl': ('perl', Color(0xFF0073A1)),
  };

  /// Marka rengini temaya göre açar ya da koyultur: CSS moru koyu temada, JavaScript sarısı açık
  /// temada kaybolmasın.
  static Color tint(Color brand, Brightness brightness) {
    final hsl = HSLColor.fromColor(brand);
    return hsl
        .withLightness(brightness == Brightness.dark ? hsl.lightness.clamp(0.60, 1.0) : hsl.lightness.clamp(0.0, 0.42))
        .toColor();
  }

  @override
  Widget build(BuildContext context) {
    final logo = logos[name];
    if (logo == null) {
      return SizedBox.square(
        dimension: size,
        child: Center(
          child: Container(
            width: size * 0.55,
            height: size * 0.55,
            decoration: BoxDecoration(
              color: name == 'C#' ? const Color(0xFF178600) : Colors.grey,
              shape: BoxShape.circle,
            ),
          ),
        ),
      );
    }
    return SvgPicture.asset(
      'assets/lang/${logo.$1}.svg',
      width: size,
      height: size,
      excludeFromSemantics: true,
      colorFilter: ColorFilter.mode(tint(logo.$2, Theme.of(context).brightness), BlendMode.srcIn),
    );
  }
}
