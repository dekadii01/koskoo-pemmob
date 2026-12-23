import 'package:flutter/material.dart';

import '../../app/app_state.dart';
import '../../app/theme.dart';
import '../../database/db_helper.dart';
import '../../models/kamar.dart';
import '../../models/kos.dart';
import '../../utils/formatters.dart';
import '../../widgets/actions.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/common.dart';
import '../../widgets/data_loader.dart';
import '../../widgets/form_fields.dart';
import '../../widgets/sheet.dart';
import 'kamar_form_page.dart';
import 'kos_list_page.dart';
import 'owner_common.dart';
import 'pemilik_shell.dart';

class _KamarData {
  const _KamarData(this.kos, this.rooms);
  final List<OwnedKos> kos;
  final List<Kamar> rooms;
}

/// Daftar Kamar (KMR-4, KMR-5): pemilih kos, statistik, cari nomor/tipe,
/// filter status terhitung dari penghuni aktif.
class KamarListPage extends StatefulWidget {
  const KamarListPage({super.key, this.kosId, this.asTab = false, this.initialStatus = ''});
  final int? kosId;
  final bool asTab;

  /// '' (semua), 'empty', atau 'occupied'.
  final String initialStatus;

  @override
  State<KamarListPage> createState() => _KamarListPageState();
}

class _KamarListPageState extends State<KamarListPage> {
  final _query = TextEditingController();
  late int? _kosId = widget.kosId;
  late String _status = widget.initialStatus;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  void _reset() {
    _query.clear();
    setState(() => _status = '');
  }

  @override
  Widget build(BuildContext context) {
    final user = AppScope.of(context).user;
    if (user == null) return const SizedBox.shrink();
    final body = DataLoader<_KamarData>(
      deps: [user.id],
      load: () async {
        final db = AppDatabase.instance;
        return _KamarData(await db.kos.listOwned(user.id), await db.kamar.listForOwner(user.id));
      },
      builder: (context, data) => _content(context, data),
    );
    return widget.asTab ? body : OwnerPushedScaffold(current: 1, child: body);
  }

  Widget _content(BuildContext context, _KamarData data) {
    final g = gutter(context);
    final validScope = _kosId == null || data.kos.any((k) => k.kos.id == _kosId);
    final scoped = data.rooms.where((r) => _kosId == null || r.kosId == _kosId).toList();
    final empty = scoped.where((r) => r.available).length;
    final q = _query.text.trim().toLowerCase();
    final results = scoped.where((r) {
      final matchQuery = q.isEmpty || r.nomor.toLowerCase().contains(q) || roomTypeMatches(r.tipe, q);
      final matchStatus = _status.isEmpty || (_status == 'occupied' ? r.occupied : _status == 'reserved' ? r.reserved : r.available);
      return matchQuery && matchStatus;
    }).toList();
    final filtered = q.isNotEmpty || _status.isNotEmpty;
    String? kosName;
    for (final k in data.kos) {
      if (k.kos.id == _kosId) kosName = k.kos.nama;
    }

    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.only(bottom: 32),
      children: [
        PageHeader(
          title: 'Daftar Kamar',
          subtitle: 'Setiap ruang, dalam satu tempat.',
          backLabel: widget.kosId != null ? 'Kembali ke daftar kos' : 'Kembali ke dashboard pemilik',
          onBack: ownerBack(context, widget.asTab),
        ),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: g),
          child: !validScope
              ? const KosUnavailable(message: 'Pilih kos yang kamu kelola untuk melihat daftar kamarnya.')
              : data.kos.isEmpty
                  ? EmptyState(
                      icon: 'house',
                      title: 'Tambahkan kosmu dulu.',
                      message: 'Kamar perlu terhubung ke kos yang kamu kelola.',
                      action: PillButton(
                        label: 'Lihat daftar kos',
                        onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const KosListPage())),
                      ),
                    )
                  : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      KosPicker(
                        options: kosFilterOptions(data.kos),
                        value: _kosId,
                        onChanged: (v) => setState(() => _kosId = v),
                      ),
                      const SizedBox(height: 16),
                      StatGrid(items: [(scoped.length, 'Total kamar'), (empty, 'Kosong'), (scoped.where((r) => r.occupied).length, 'Terisi')]),
                      const SizedBox(height: 16),
                      PillButton(
                        label: 'Tambah Kamar',
                        icon: 'plus',
                        expand: true,
                        onPressed: () => Navigator.of(context)
                            .push(MaterialPageRoute(builder: (_) => KamarFormPage(kosId: _kosId))),
                      ),
                      const SizedBox(height: 24),
                      SearchField(controller: _query, hint: 'Cari nomor atau tipe kamar…', onChanged: (_) => setState(() {})),
                      const SizedBox(height: 12),
                      Wrap(spacing: 8, runSpacing: 8, children: [
                        ChoicePill(label: 'Semua', count: scoped.length, selected: _status.isEmpty, onTap: () => setState(() => _status = '')),
                        ChoicePill(label: 'Direservasi', count: scoped.where((r) => r.reserved).length, selected: _status == 'reserved', onTap: () => setState(() => _status = 'reserved')),
                        ChoicePill(label: 'Kosong', count: empty, selected: _status == 'empty', onTap: () => setState(() => _status = 'empty')),
                        ChoicePill(
                            label: 'Terisi',
                            count: scoped.where((r) => r.occupied).length,
                            selected: _status == 'occupied',
                            onTap: () => setState(() => _status = 'occupied')),
                      ]),
                      ResultBar(
                        text: '${results.length} kamar${filtered ? ' ditemukan' : ' di ${kosName ?? 'semua kos'}'}',
                        onReset: filtered ? _reset : null,
                        resetLabel: 'Reset filter',
                      ),
                      if (results.isEmpty)
                        EmptyState(
                          icon: filtered ? 'search' : 'bed',
                          title: filtered ? 'Kamarnya belum ketemu.' : 'Belum ada kamar tercatat.',
                          message: filtered
                              ? 'Coba nomor lain, tipe AC atau Non-AC, atau ubah filter statusnya.'
                              : 'Kamar yang ditambahkan pada kos ini akan muncul di sini.',
                          action: filtered ? PillButton(label: 'Reset pencarian', height: 44, onPressed: _reset) : null,
                        )
                      else
                        for (final r in results) ...[_RoomCard(room: r), const SizedBox(height: 12)],
                      const FootNote('Status mengikuti penghuni aktif di setiap kamar.'),
                    ]),
        ),
      ],
    );
  }
}

class _RoomCard extends StatelessWidget {
  const _RoomCard({required this.room});
  final Kamar room;
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.border2),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const IconTile(icon: 'bed', background: AppColors.soft),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(room.kosNama, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.s(11, color: AppColors.subtle, height: 20)),
              Text('Kamar ${room.nomor}', style: T.s(20, weight: T.w600, height: 28, spacing: -.5)),
            ]),
          ),
          room.occupied
              ? const StatusBadge(label: 'Terisi')
              : StatusBadge(label: room.statusLabel, strong: room.available, icon: room.available ? 'check' : null),
        ]),
        const SizedBox(height: 16),
        Text.rich(TextSpan(children: [
          TextSpan(text: Fmt.rupiah(room.harga), style: T.s(23, weight: T.w500, height: 32, spacing: -.6)),
          TextSpan(text: ' / bulan', style: T.s(11, color: AppColors.subtle)),
        ])),
        const SizedBox(height: 4),
        Text('Tipe ${room.tipe}', style: T.s(11, color: AppColors.inkMuted, height: 20)),
        const SizedBox(height: 12),
        if (room.fasilitas.isEmpty)
          Text('Belum ada fasilitas tercatat.', style: T.s(11, color: AppColors.subtle, height: 20))
        else
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final f in room.fasilitas) SoftBadge(f, color: AppColors.secondary, border: AppColors.border),
          ]),
        const SizedBox(height: 16),
        const Divider(color: Color(0xFFE5E5E5)),
        const SizedBox(height: 12),
        Row(children: [
          AppIcon(room.occupied ? 'user' : 'house', size: 16, color: AppColors.inkMuted),
          const SizedBox(width: 8),
          Expanded(
            child: Text(room.occupied ? (room.activePenghuniNama ?? 'Penghuni aktif') : (room.reserved ? 'Ditahan untuk reservasi · Lihat Pengajuan Sewa' : 'Siap untuk penghuni baru'),
                style: T.s(11, color: AppColors.inkMuted, height: 20)),
          ),
          PillButton(
            label: 'Ubah',
            icon: 'pencil',
            variant: PillVariant.secondary,
            height: 44,
            fontSize: 11,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            semanticLabel: 'Ubah kamar ${room.nomor}',
            onPressed: () => Navigator.of(context)
                .push(MaterialPageRoute(builder: (_) => KamarFormPage(kosId: room.kosId, kamarId: room.id))),
          ),
          const SizedBox(width: 8),
          CircleIconButton(
            icon: 'arrow',
            iconSize: 16,
            label: 'Rincian kamar ${room.nomor} di ${room.kosNama}',
            background: Colors.white,
            onPressed: () => _showRoomInfo(context, room),
          ),
        ]),
      ]),
    );
  }
}

/// Pencocokan tipe kamar dengan kata cari huruf kecil [q]. "ac" dicari sebagai
/// kata utuh ("AC Deluxe") dan tidak ikut mencocokkan "Non-AC".
bool roomTypeMatches(String tipe, String q) {
  final type = tipe.toLowerCase();
  if (q != 'ac') return type.contains(q);
  return type.replaceAll(RegExp(r'\bnon[\s-]*ac\b'), '').contains(RegExp(r'\bac\b'));
}

/// Rincian kamar + hapus (KMR-6: ditolak bila pernah dihuni).
void _showRoomInfo(BuildContext context, Kamar room) {
  final user = AppScope.read(context).user!;
  showAppSheet<void>(
    context,
    title: 'Kamar ${room.nomor}',
    builder: (ctx) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(color: AppColors.muted, borderRadius: BorderRadius.circular(24)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${room.kosNama} · ${room.tipe}', style: T.s(12, color: AppColors.inkMuted)),
          const SizedBox(height: 12),
          Text.rich(TextSpan(children: [
            TextSpan(text: Fmt.rupiah(room.harga), style: T.s(28, weight: T.w500, color: AppColors.ink, height: 36, spacing: -.8)),
            TextSpan(text: ' / bulan', style: T.s(12, color: AppColors.subtle)),
          ])),
          const SizedBox(height: 12),
          Text(room.occupied ? 'Ditempati ${room.activePenghuniNama ?? 'penghuni aktif'}' : (room.reserved ? 'Kamar direservasi · Lihat Pengajuan Sewa' : 'Kamar kosong · Siap ditempati'),
              style: T.s(12, color: AppColors.ink, height: 24)),
        ]),
      ),
      const SizedBox(height: 20),
      Text('Fasilitas kamar', style: T.s(16, weight: T.w600, color: AppColors.ink)),
      const SizedBox(height: 12),
      if (room.fasilitas.isEmpty)
        Text('Belum ada fasilitas tercatat.', style: T.body())
      else
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final f in room.fasilitas)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(99), border: Border.all(color: AppColors.border)),
              child: Text(f, style: T.s(12, color: AppColors.ink)),
            ),
        ]),
      const SizedBox(height: 24),
      PillButton(
        label: 'Hapus Kamar',
        variant: PillVariant.secondary,
        expand: true,
        onPressed: room.everOccupied || room.reserved
            ? null
            : () async {
                Navigator.of(ctx).pop();
                final ok = await showConfirmSheet(
                  context,
                  title: 'Hapus kamar?',
                  object: SheetObjectCard(icon: 'bed', title: 'Kamar ${room.nomor}', subtitle: '${room.kosNama} · ${Fmt.rupiah(room.harga)}'),
                  message: 'Kamar ini belum pernah dihuni dan akan dihapus dari kos, termasuk riwayat pengajuan sewanya. Tindakan ini tidak dapat dibatalkan.',
                  confirmLabel: 'Hapus Kamar',
                );
                if (!ok || !context.mounted) return;
                await runAction(context, () async {
                  await AppDatabase.instance.kamar.delete(user.id, room.id);
                  if (context.mounted) AppScope.read(context).bump();
                  showToast('Kamar dihapus.');
                });
              },
      ),
      if (room.everOccupied || room.reserved) ...[
        const SizedBox(height: 8),
        Text(
            room.everOccupied
                ? 'Kamar ini pernah memiliki penghuni sehingga tidak dapat dihapus. Riwayatnya tetap disimpan.'
                : 'Kamar ini sedang direservasi. Batalkan reservasinya di Pengajuan Sewa sebelum menghapus kamar.',
            style: T.s(11, color: AppColors.inkMuted, height: 22)),
      ],
    ]),
  );
}
