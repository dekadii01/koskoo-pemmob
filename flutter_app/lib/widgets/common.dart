import 'package:flutter/material.dart';

import '../app/theme.dart';
import '../utils/formatters.dart';
import 'app_icon.dart';

enum PillVariant { primary, secondary, light, tertiary }

/// Tombol pil hitam/putih (design.md bagian 7).
class PillButton extends StatelessWidget {
  const PillButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = PillVariant.primary,
    this.icon,
    this.expand = false,
    this.height = 48,
    this.fontSize = 13,
    this.loading = false,
    this.padding = const EdgeInsets.symmetric(horizontal: 20),
    this.semanticLabel,
  });

  final String label;
  final VoidCallback? onPressed;
  final PillVariant variant;
  final String? icon;
  final bool expand;
  final double height;
  final double fontSize;
  final bool loading;
  final EdgeInsets padding;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !loading;
    final (bg, fg, border) = switch (variant) {
      PillVariant.primary => (AppColors.inkStrong, Colors.white, null),
      PillVariant.secondary => (Colors.white, AppColors.inkStrong, AppColors.borderAction),
      PillVariant.light => (Colors.white, AppColors.inkStrong, null),
      PillVariant.tertiary => (Colors.transparent, AppColors.secondary, null),
    };
    final content = Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (loading) ...[
          SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: fg)),
          const SizedBox(width: 8),
        ] else if (icon != null) ...[
          AppIcon(icon!, size: 16, color: fg),
          const SizedBox(width: 8),
        ],
        Flexible(
          child: Text(
            label,
            textAlign: TextAlign.center,
            overflow: TextOverflow.ellipsis,
            style: T.s(fontSize, weight: T.w500, color: fg, height: 20).copyWith(
                  decoration: variant == PillVariant.tertiary ? TextDecoration.underline : null,
                  decorationColor: fg,
                ),
          ),
        ),
      ],
    );
    return Semantics(
      button: true,
      enabled: enabled,
      label: semanticLabel,
      child: Opacity(
        opacity: enabled ? 1 : (loading ? .6 : .4),
        child: Material(
          color: bg,
          shape: StadiumBorder(side: border == null ? BorderSide.none : BorderSide(color: border)),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: enabled ? onPressed : null,
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: height, minWidth: 44),
              child: Padding(padding: padding, child: Center(
                widthFactor: expand ? null : 1,
                heightFactor: 1,
                child: ExcludeSemantics(excluding: semanticLabel != null, child: content),
              )),
            ),
          ),
        ),
      ),
    );
  }
}

/// Tombol ikon bulat (kembali, tutup, tambah).
class CircleIconButton extends StatelessWidget {
  const CircleIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    required this.label,
    this.size = 44,
    this.iconSize = 20,
    this.background = AppColors.muted,
    this.foreground = AppColors.inkStrong,
    this.border,
    this.filled = false,
  });
  final String icon;
  final VoidCallback? onPressed;
  final String label;
  final double size;
  final double iconSize;
  final Color background;
  final Color foreground;
  final Color? border;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: onPressed != null,
      label: label,
      child: Opacity(
        opacity: onPressed == null ? .4 : 1,
        child: Material(
          color: background,
          shape: CircleBorder(side: border == null ? BorderSide.none : BorderSide(color: border!)),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onPressed,
            child: SizedBox(
              width: size,
              height: size,
              child: Center(child: AppIcon(icon, size: iconSize, color: foreground, filled: filled)),
            ),
          ),
        ),
      ),
    );
  }
}

/// Header halaman daftar/form: tombol kembali 44 px + judul 25 px + subjudul.
class PageHeader extends StatelessWidget {
  const PageHeader({super.key, required this.title, this.subtitle, this.onBack, this.backLabel = 'Kembali', this.trailing});
  final String title;
  final String? subtitle;
  final VoidCallback? onBack;
  final String backLabel;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final g = gutter(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(g, 12, g, 20),
      child: Row(
        children: [
          if (onBack != null) ...[
            CircleIconButton(icon: 'back', onPressed: onBack, label: backLabel),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Semantics(
              header: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: onBack != null ? T.pageTitle() : T.tabTitle()),
                  if (subtitle != null) Text(subtitle!, style: T.subtitle()),
                ],
              ),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.size = 20});
  final String text;
  final double size;
  @override
  Widget build(BuildContext context) =>
      Semantics(header: true, child: Text(text, style: T.s(size, weight: T.w600, height: 28, spacing: -.6)));
}

/// Kartu abu-abu empty state (design.md bagian 7).
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.action,
    this.large = false,
    this.secondary,
  });
  final String icon;
  final String title;
  final String message;
  final Widget? action;
  final Widget? secondary;
  final bool large;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      constraints: BoxConstraints(minHeight: large ? 360 : 0),
      padding: EdgeInsets.symmetric(horizontal: 24, vertical: large ? 40 : 36),
      decoration: BoxDecoration(color: AppColors.muted, borderRadius: BorderRadius.circular(large ? 28 : 25)),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (large)
            Container(
              width: 72,
              height: 72,
              margin: const EdgeInsets.only(bottom: 24),
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.soft2),
              ),
              child: Center(child: AppIcon(icon, size: 32, color: AppColors.secondary)),
            )
          else
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: AppIcon(icon, size: 32, color: AppColors.subtle),
            ),
          Text(
            title,
            textAlign: TextAlign.center,
            style: large
                ? T.s(24, weight: T.w500, height: 30, spacing: -.7)
                : T.s(21, weight: T.w500, height: 28),
          ),
          const SizedBox(height: 12),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 260),
            child: Text(message, textAlign: TextAlign.center, style: T.body()),
          ),
          if (action != null) ...[const SizedBox(height: 22), action!],
          if (secondary != null) ...[const SizedBox(height: 8), secondary!],
        ],
      ),
    );
  }
}

/// Ringkasan tiga kolom rata tengah dengan divider tipis.
class StatGrid extends StatelessWidget {
  const StatGrid({super.key, required this.items, this.background = AppColors.muted, this.radius = 25});
  final List<(int, String)> items;
  final Color background;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 20),
      decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(radius)),
      child: IntrinsicHeight(
        child: Row(
          children: [
            for (var i = 0; i < items.length; i++) ...[
              if (i > 0) const VerticalDivider(width: 1, thickness: 1, color: AppColors.border),
              Expanded(
                child: Column(
                  children: [
                    Text(Fmt.twoDigits(items[i].$1), style: T.s(27, weight: T.w500, height: 36, spacing: -.8)),
                    const SizedBox(height: 4),
                    Text(items[i].$2, textAlign: TextAlign.center, style: T.s(10, color: AppColors.inkMuted, height: 20)),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Kartu hitam ringkasan nominal (pembayaran/belum bayar).
class DarkSummaryCard extends StatelessWidget {
  const DarkSummaryCard({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    this.footer,
    this.valueSize = 32,
  });
  final String label;
  final String value;
  final String icon;
  final Widget? footer;
  final double valueSize;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(color: AppColors.inkStrong, borderRadius: BorderRadius.circular(28)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(label, style: T.s(12, color: Colors.white.withValues(alpha: .65)))),
              AppIcon(icon, color: Colors.white.withValues(alpha: .65)),
            ],
          ),
          const SizedBox(height: 16),
          Text(value, style: T.s(valueSize, weight: T.w500, color: Colors.white, height: 40, spacing: -1)),
          if (footer != null) ...[
            const SizedBox(height: 20),
            Container(height: 1, color: Colors.white.withValues(alpha: .15)),
            const SizedBox(height: 16),
            footer!,
          ],
        ],
      ),
    );
  }
}

/// Badge status pil (Aktif hitam / lainnya outline).
class StatusBadge extends StatelessWidget {
  const StatusBadge({super.key, required this.label, this.strong = false, this.icon});
  final String label;
  final bool strong;
  final String? icon;
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: strong ? AppColors.inkStrong : Colors.white,
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: strong ? AppColors.inkStrong : const Color(0xFFD4D4D4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            AppIcon(icon!, size: 12, color: strong ? Colors.white : AppColors.inkMuted),
            const SizedBox(width: 4),
          ],
          Text(label, style: T.s(10, color: strong ? Colors.white : AppColors.inkMuted, height: 16)),
        ],
      ),
    );
  }
}

/// Badge netral abu-abu (tipe kos, kategori).
class SoftBadge extends StatelessWidget {
  const SoftBadge(this.label, {super.key, this.background = Colors.white, this.color = AppColors.inkStrong, this.border});
  final String label;
  final Color background;
  final Color color;
  final Color? border;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(99),
          border: border == null ? null : Border.all(color: border!),
        ),
        child: Text(label, style: T.s(10, color: color, height: 16)),
      );
}

class InitialsAvatar extends StatelessWidget {
  const InitialsAvatar({super.key, required this.name, this.size = 48, this.background = AppColors.soft2, this.fontSize = 15});
  final String name;
  final double size;
  final Color background;
  final double fontSize;
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(color: background, shape: BoxShape.circle),
          alignment: Alignment.center,
          child: Text(Fmt.initials(name), style: T.s(fontSize, weight: T.w500, color: AppColors.secondary)),
        ),
      );
}

/// Baris label–nilai (dt/dd).
class InfoRow extends StatelessWidget {
  const InfoRow({super.key, required this.label, required this.value, this.fontSize = 12});
  final String label;
  final String value;
  final double fontSize;
  @override
  Widget build(BuildContext context) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: T.s(fontSize, color: AppColors.subtle, height: 20)),
          const SizedBox(width: 20),
          Expanded(
            child: Text(value, textAlign: TextAlign.right, style: T.s(fontSize, height: 20)),
          ),
        ],
      );
}

/// Input pencarian dengan ikon kiri (min tinggi 52).
class SearchField extends StatelessWidget {
  const SearchField({
    super.key,
    required this.controller,
    required this.hint,
    required this.onChanged,
    this.filled = false,
  });
  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onChanged;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(18),
      borderSide: filled ? BorderSide.none : const BorderSide(color: AppColors.border2),
    );
    return TextField(
      controller: controller,
      onChanged: onChanged,
      textInputAction: TextInputAction.search,
      style: T.s(13.5, height: 24),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: T.s(13.5, color: AppColors.subtle2),
        filled: true,
        fillColor: filled ? AppColors.muted : Colors.white,
        prefixIcon: const Padding(
          padding: EdgeInsets.only(left: 16, right: 10),
          child: AppIcon('search', size: 18, color: AppColors.subtle, strokeWidth: 1.6),
        ),
        prefixIconConstraints: const BoxConstraints(minWidth: 44, minHeight: 52),
        contentPadding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
        border: border,
        enabledBorder: border,
        focusedBorder: border.copyWith(borderSide: const BorderSide(color: AppColors.inkStrong, width: 1.5)),
      ),
    );
  }
}

/// Chip pilihan tunggal (radio chip): aktif hitam/putih.
class ChoicePill extends StatelessWidget {
  const ChoicePill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.count,
    this.icon,
    this.minHeight = 44,
    this.fontSize = 12,
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final int? count;
  final String? icon;
  final double minHeight;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? Colors.white : AppColors.ink;
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? AppColors.inkStrong : Colors.white,
        shape: StadiumBorder(side: BorderSide(color: selected ? AppColors.inkStrong : const Color(0xFFE1E1E1))),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: minHeight),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (icon != null) ...[AppIcon(icon!, size: 16, color: fg), const SizedBox(width: 6)],
                  Text(label, style: T.s(fontSize, weight: T.w500, color: fg)),
                  if (count != null) ...[
                    const SizedBox(width: 8),
                    Text('$count', style: T.s(10, color: selected ? Colors.white.withValues(alpha: .65) : AppColors.inactive)),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Footer aksi sticky (Batal/Simpan) pengganti bottom navigation pada form.
class FooterBar extends StatelessWidget {
  const FooterBar({super.key, required this.children, this.top = 12});
  final List<Widget> children;
  final double top;
  @override
  Widget build(BuildContext context) {
    final g = gutter(context);
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: .95),
        border: const Border(top: BorderSide(color: AppColors.divider)),
      ),
      padding: EdgeInsets.fromLTRB(g, top, g, bottom > 16 ? bottom : 16),
      child: Row(children: [
        for (var i = 0; i < children.length; i++) ...[if (i > 0) const SizedBox(width: 12), children[i]],
      ]),
    );
  }
}

/// Tautan "Reset" bergaris bawah kecil.
class TextLink extends StatelessWidget {
  const TextLink({super.key, required this.label, required this.onTap, this.size = 11, this.color = AppColors.secondary});
  final String label;
  final VoidCallback onTap;
  final double size;
  final Color color;
  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 36),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Center(
              widthFactor: 1,
              heightFactor: 1,
              child: Text(label,
                  style: T.s(size, color: color).copyWith(decoration: TextDecoration.underline, decorationColor: color)),
            ),
          ),
        ),
      );
}

/// Baris hitungan hasil + tombol reset.
class ResultBar extends StatelessWidget {
  const ResultBar({super.key, required this.text, this.onReset, this.resetLabel = 'Reset pencarian'});
  final String text;
  final VoidCallback? onReset;
  final String resetLabel;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 20, bottom: 12),
        child: Row(
          children: [
            Expanded(child: Semantics(liveRegion: true, child: Text(text, style: T.meta()))),
            if (onReset != null) TextLink(label: resetLabel, onTap: onReset!),
          ],
        ),
      );
}

/// Kartu ikon kecil (wadah ikon 44–48 radius 15–17).
class IconTile extends StatelessWidget {
  const IconTile({super.key, required this.icon, this.size = 48, this.radius = 17, this.background = Colors.white, this.iconSize = 24, this.color = AppColors.inkMuted});
  final String icon;
  final double size;
  final double radius;
  final Color background;
  final double iconSize;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(radius)),
        alignment: Alignment.center,
        child: AppIcon(icon, size: iconSize, color: color),
      );
}

/// Kartu pengantar form (ikon + judul + deskripsi kecil).
class IntroCard extends StatelessWidget {
  const IntroCard({super.key, required this.icon, required this.title, required this.message});
  final String icon;
  final String title;
  final String message;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(color: AppColors.muted, borderRadius: BorderRadius.circular(23)),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            IconTile(icon: icon),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: T.s(16, weight: T.w500, height: 24)),
                  const SizedBox(height: 4),
                  Text(message, style: T.s(11, color: AppColors.subtle, height: 22)),
                ],
              ),
            ),
          ],
        ),
      );
}

/// Catatan kecil abu-abu di bawah halaman.
class FootNote extends StatelessWidget {
  const FootNote(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 24),
        child: Text(text, textAlign: TextAlign.center, style: T.s(10, color: AppColors.faint, height: 20)),
      );
}
