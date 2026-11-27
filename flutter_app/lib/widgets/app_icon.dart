import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Ikon outline yang sama dengan `<symbol>` SVG di index.html
/// (viewBox 24, `fill-none stroke-current`).
class AppIcon extends StatelessWidget {
  const AppIcon(
    this.name, {
    super.key,
    this.size = 20,
    this.color,
    this.strokeWidth = 1.5,
    this.filled = false,
    this.semanticLabel,
  });

  final String name;
  final double size;
  final Color? color;
  final double strokeWidth;

  /// Mengisi bentuk (hati tersimpan, bintang rating).
  final bool filled;
  final String? semanticLabel;

  static const Map<String, String> _symbols = {
    'heart': '<path d="M20.8 4.6a5.3 5.3 0 0 0-7.5 0L12 6l-1.3-1.4a5.3 5.3 0 0 0-7.5 7.5L12 21l8.8-8.9a5.3 5.3 0 0 0 0-7.5Z"/>',
    'arrow': '<path d="M5 12h14m-6-6 6 6-6 6"/>',
    'back': '<path d="M19 12H5m6-6-6 6 6 6"/>',
    'bell': '<path d="M5 17h14l-2-3V9a5 5 0 0 0-10 0v5l-2 3Zm4 4h6"/>',
    'search': '<circle cx="10.5" cy="10.5" r="7"/><path d="m16 16 5 5"/>',
    'list': '<path d="M3 3h18M3 21h18"/><rect x="5" y="9" width="14" height="6" rx="2"/>',
    'spark': '<path d="M12 3v18M3 12h18M5.6 5.6l12.8 12.8m0-12.8L5.6 18.4"/>',
    'check': '<path d="m5 12 4 4L19 6"/>',
    'bed': '<path d="M3 18V7m18 11V7M3 15h18M3 10h18v5M6 10V6h12v4M3 18v3m18-3v3"/>',
    'bath': '<path d="M3 12h18v3a5 5 0 0 1-5 5H8a5 5 0 0 1-5-5v-3Zm2 0V5a3 3 0 0 1 6 0M6 20v2m12-2v2m-8-17h3"/>',
    'sun': '<circle cx="12" cy="12" r="4"/><path d="M12 2v2m0 16v2M2 12h2m16 0h2M5 5l1.5 1.5m11 11L19 19M5 19l1.5-1.5m11-11L19 5"/>',
    'wifi': '<path d="M3 8a14 14 0 0 1 18 0M6 12a9 9 0 0 1 12 0m-9 4a4 4 0 0 1 6 0"/><circle cx="12" cy="20" r=".7"/>',
    'car': '<path d="m5 8 2-5h10l2 5M3 9h18v9H3zM5 18v3m14-3v3M6 13h2m8 0h2"/>',
    'leaf': '<path d="M20 3C9 1 2 8 5 16c8 7 17-1 15-13ZM4 21 16 9"/>',
    'chevron': '<path d="m6 9 6 6 6-6"/>',
    'kos-putra': '<circle cx="12" cy="4" r="2"/><path d="M8 21v-7H6.5l1-5a2 2 0 0 1 2-1.5h5a2 2 0 0 1 2 1.5l1 5H16v7m-4-7v7M9 8v6h6V8"/>',
    'kos-putri': '<circle cx="12" cy="4" r="2"/><path d="M8 12 6.5 14M16 12l1.5 2M10 18v4m4-4v4M9.5 8h5l3 10h-11z"/>',
    'kos-campur': '<circle cx="8" cy="6" r="2.5"/><circle cx="17" cy="7" r="2"/><path d="M2.5 21v-4a5.5 5.5 0 0 1 11 0v4Zm14-8a4.5 4.5 0 0 1 5 4.5V21H17"/>',
    'filter': '<path d="M4 6h16M4 12h16M4 18h16"/><circle cx="8" cy="6" r="2" fill="white"/><circle cx="16" cy="12" r="2" fill="white"/><circle cx="10" cy="18" r="2" fill="white"/>',
    'star': '<path d="m12 3 2.8 5.7 6.2.9-4.5 4.4 1.1 6.2L12 17.3l-5.6 2.9 1.1-6.2L3 9.6l6.2-.9Z"/>',
    'user': '<circle cx="12" cy="7" r="4"/><path d="M4 22v-3a8 8 0 0 1 16 0v3"/>',
    'chat': '<path d="M21 11.5a9 9 0 0 1-13.3 7.9L3 21l1.6-4.7A9 9 0 1 1 21 11.5Z"/><path d="M8 8.5c.8 3.6 2.9 5.7 6.5 6.5l1-2-2-1-1 1c-1.5-.6-2.4-1.5-3-3l1-1-1-2z"/>',
    'logout': '<path d="M9 4H4v16h5m5-12 4 4-4 4M8 12h11"/>',
    'house': '<path d="m3 10 9-7 9 7v11h-6v-7H9v7H3z"/>',
    'box': '<path d="m3 7 9-4 9 4v10l-9 4-9-4V7Zm0 0 9 4 9-4M12 11v10M7.5 5l9 4"/>',
    'laptop': '<rect x="4" y="4" width="16" height="12" rx="1.5"/><path d="m4 16-2 4h20l-2-4M9 20h6"/>',
    'shirt': '<path d="m8 3-5 3-2 5 4 2 1-2v10h12V11l1 2 4-2-2-5-5-3a4 4 0 0 1-8 0Z"/>',
    'utensils': '<path d="M4 3v6a3 3 0 0 0 6 0V3M7 3v18M17 3c-3 4-3 9 0 9h2M19 3v18"/>',
    'plus': '<path d="M12 5v14M5 12h14"/>',
    'pencil': '<path d="m15 4 5 5M4 20l5-1L21 7a2 2 0 0 0-5-5L4 14z"/>',
    'shield': '<path d="m12 3 8 3v6c0 5-8 9-8 9s-8-4-8-9V6z"/><path d="m8 12 3 3 5-6"/>',
    'receipt': '<path d="M5 3h14v19l-3-2-4 2-4-2-3 2V3ZM8 7h8M8 11h8M8 15h4"/>',
    'pin': '<path d="M20 10c0 6-8 11-8 11S4 16 4 10a8 8 0 1 1 16 0Z"/><circle cx="12" cy="10" r="2.5"/>',
    'close': '<path d="m6 6 12 12M6 18 18 6"/>',
    'eye': '<path d="M2 12s3.6-7 10-7 10 7 10 7-3.6 7-10 7S2 12 2 12Z"/><circle cx="12" cy="12" r="3"/>',
    'eye-off': '<path d="M3 3l18 18M10.6 5.1A10 10 0 0 1 12 5c6.4 0 10 7 10 7a17 17 0 0 1-3.2 4.2M6.6 6.6C3.8 8.4 2 12 2 12s3.6 7 10 7c1.8 0 3.4-.5 4.8-1.3M9.9 9.9a3 3 0 0 0 4.2 4.2"/>',
    'trash': '<path d="M4 7h16M9 7V4h6v3m-8 0 1 13h8l1-13"/>',
    'camera': '<path d="M3 8h4l2-3h6l2 3h4v11H3z"/><circle cx="12" cy="13" r="3.5"/>',
    'image': '<rect x="3" y="4" width="18" height="16" rx="2"/><path d="m3 16 5-5 4 4 3-3 6 6"/><circle cx="15.5" cy="8.5" r="1.5"/>',
  };

  static const _roundCaps = {'kos-putra', 'kos-putri', 'kos-campur', 'eye', 'eye-off', 'trash', 'camera', 'image'};

  static String _hex(Color c) {
    final argb = c.toARGB32();
    return '#${(argb & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final resolved = color ?? IconTheme.of(context).color ?? const Color(0xFF181818);
    final hex = _hex(resolved);
    final opacity = resolved.a;
    final body = _symbols[name] ?? _symbols['spark']!;
    final caps = _roundCaps.contains(name) ? ' stroke-linecap="round" stroke-linejoin="round"' : '';
    final svg = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="${filled ? hex : 'none'}" '
        'stroke="$hex" stroke-width="$strokeWidth"$caps>$body</svg>';
    Widget icon = SvgPicture.string(svg, width: size, height: size);
    if (opacity < 1) icon = Opacity(opacity: opacity, child: icon);
    return Semantics(
      label: semanticLabel,
      excludeSemantics: semanticLabel == null,
      child: SizedBox(width: size, height: size, child: icon),
    );
  }

  static String forKosType(String jenis) => switch (jenis) {
        'Putra' => 'kos-putra',
        'Putri' => 'kos-putri',
        _ => 'kos-campur',
      };

  static String forFacility(String facility) => switch (facility) {
        'AC' => 'sun',
        'Wi-Fi' => 'wifi',
        'KM dalam' => 'bath',
        'Parkir motor' => 'car',
        'Kasur' => 'bed',
        'Lemari' => 'box',
        'Meja belajar' => 'laptop',
        _ => 'check',
      };
}
