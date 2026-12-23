import 'package:flutter/material.dart';

import '../../app/app_state.dart';
import '../../app/theme.dart';
import '../../database/db_helper.dart';
import '../../database/penghuni_dao.dart';
import '../../models/barang.dart';
import '../../utils/validators.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/bottom_nav.dart';
import '../../widgets/common.dart';
import '../../widgets/data_loader.dart';
import 'barang_detail_page.dart';
import 'barang_form_page.dart';

class _BarangData {
  const _BarangData(this.tenancy, this.items);
  final TenancyDetail? tenancy;
  final List<Barang> items;
}

/// Daftar Barang (BRG-2, BRG-3): ringkasan `N barang (M unit)`, pencarian
/// nama, filter kategori (DropdownButton) dan kondisi (ChoiceChip).
class BarangListPage extends StatefulWidget {
  const BarangListPage({super.key});
  @override
  State<BarangListPage> createState() => _BarangListPageState();
}

class _BarangListPageState extends State<BarangListPage> {
  final _query = TextEditingController();
  String _category = '';
  String _condition = '';

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  void _reset() {
    _query.clear();
    setState(() {
      _category = '';
      _condition = '';
    });
  }

  @override
  Widget build(BuildContext context) {
    final user = AppScope.of(context).user;
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: user == null
            ? _statusPage(const _NoAccess())
            : DataLoader<_BarangData>(
                deps: [user.id],
                load: () async {
                  final db = AppDatabase.instance;
                  final tenancy = await db.penghuni.tenancyDetail(user.id);
                  final items = tenancy == null ? <Barang>[] : await db.barang.list(user.id);
                  return _BarangData(tenancy, items);
                },
                statusFrame: _statusPage,
                builder: (context, data) => data.tenancy == null ? _statusPage(const _NoAccess()) : _content(data),
              ),
      ),
      bottomNavigationBar: const RoleBottomNav(items: pencariNav, current: 2, horizontalPadding: false),
    );
  }

  Widget _header() => PageHeader(
        title: 'Daftar Barang',
        subtitle: 'Catatan kecil barang di kamarmu.',
        backLabel: 'Kembali ke Kos Saya',
        onBack: () => Navigator.of(context).maybePop(),
      );

  /// Halaman tanpa daftar: memuat, error, atau belum terhubung.
  Widget _statusPage(Widget child) => ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          _header(),
          Padding(padding: EdgeInsets.symmetric(horizontal: gutter(context)), child: child),
        ],
      );

  Widget _content(_BarangData data) {
    final all = data.items;
    final q = _query.text.trim().toLowerCase();
    final results = all
        .where((b) =>
            (q.isEmpty || b.nama.toLowerCase().contains(q)) &&
            (_category.isEmpty || b.kategori == _category) &&
            (_condition.isEmpty || b.kondisi == _condition))
        .toList();
    final filtered = q.isNotEmpty || _category.isNotEmpty || _condition.isNotEmpty;
    final g = gutter(context);

    // Item pertama = header, total, dan filter; item terakhir = catatan kaki.
    return ListView.builder(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.only(bottom: 32),
      itemCount: results.length + 2,
      itemBuilder: (context, index) {
        if (index == 0) {
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _header(),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: g),
              child: _controls(all, results, data.tenancy!, filtered: filtered),
            ),
          ]);
        }
        if (index == results.length + 1) {
          return Padding(
            padding: EdgeInsets.symmetric(horizontal: g),
            child: const FootNote('Catatan barang pribadi · Hanya terlihat oleh akunmu'),
          );
        }
        final b = results[index - 1];
        return Padding(
          key: ValueKey(b.id),
          padding: EdgeInsets.fromLTRB(g, 0, g, 10),
          child: _BarangTile(barang: b),
        );
      },
    );
  }

  /// Total barang, tombol tambah, pencarian, filter, dan pesan daftar kosong.
  Widget _controls(List<Barang> all, List<Barang> results, TenancyDetail t, {required bool filtered}) {
    int units(List<Barang> list) => list.fold(0, (s, b) => s + b.jumlah);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(color: AppColors.muted, borderRadius: BorderRadius.circular(25)),
        child: Row(children: [
          const IconTile(icon: 'box', color: AppColors.secondary),
          const SizedBox(width: 16),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text.rich(TextSpan(children: [
                TextSpan(text: '${all.length} barang ', style: T.s(21, weight: T.w500, height: 28, spacing: -.6)),
                TextSpan(text: '(${units(all)} unit)', style: T.s(14, color: AppColors.subtle)),
              ])),
              const SizedBox(height: 4),
              Text('${t.kos.nama} · Kamar ${t.kamar.nomor}', style: T.s(11, color: AppColors.subtle, height: 20)),
            ]),
          ),
        ]),
      ),
      const SizedBox(height: 20),
      PillButton(
        label: 'Tambah Barang',
        icon: 'plus',
        expand: true,
        onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const BarangFormPage())),
      ),
      const SizedBox(height: 20),
      SearchField(controller: _query, hint: 'Cari nama barang…', onChanged: (_) => setState(() {})),
      const SizedBox(height: 12),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(color: AppColors.muted, borderRadius: BorderRadius.circular(17)),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<String>(
            value: _category,
            isExpanded: true,
            itemHeight: 52,
            icon: const AppIcon('chevron', size: 16, color: AppColors.subtle),
            style: T.s(13, color: AppColors.ink, height: 24),
            borderRadius: BorderRadius.circular(17),
            dropdownColor: Colors.white,
            items: [
              const DropdownMenuItem(value: '', child: Text('Semua kategori')),
              for (final c in Ref.itemCategories) DropdownMenuItem(value: c, child: Text(c)),
            ],
            onChanged: (v) => setState(() => _category = v ?? ''),
          ),
        ),
      ),
      const SizedBox(height: 12),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final c in const ['', 'Baik', 'Rusak'])
          ChoiceChip(
            label: Text(c.isEmpty ? 'Semua kondisi' : c),
            selected: _condition == c,
            showCheckmark: false,
            onSelected: (_) => setState(() => _condition = c),
            labelStyle: T.s(12, weight: T.w500, color: _condition == c ? Colors.white : AppColors.ink),
            selectedColor: AppColors.inkStrong,
            backgroundColor: Colors.white,
            side: BorderSide(color: _condition == c ? AppColors.inkStrong : const Color(0xFFE1E1E1)),
            shape: const StadiumBorder(),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          ),
      ]),
      ResultBar(
        text: '${results.length} barang · ${units(results)} unit${filtered ? ' ditemukan' : ''}',
        onReset: filtered ? _reset : null,
        resetLabel: 'Reset filter',
      ),
      if (results.isEmpty)
        EmptyState(
          icon: all.isEmpty ? 'box' : 'search',
          title: all.isEmpty ? 'Belum ada barang tercatat.' : 'Belum ketemu barangnya.',
          message: all.isEmpty
              ? 'Catatan barang pribadimu akan terkumpul di sini.'
              : 'Coba nama lain atau longgarkan filter kategori dan kondisinya.',
          action: all.isEmpty ? null : PillButton(label: 'Reset pencarian', height: 44, onPressed: _reset),
        ),
    ]);
  }
}

class _BarangTile extends StatelessWidget {
  const _BarangTile({required this.barang});
  final Barang barang;
  @override
  Widget build(BuildContext context) {
    final rusak = barang.kondisi == 'Rusak';
    return Container(
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(21),
        border: Border.all(color: AppColors.soft2),
      ),
      padding: const EdgeInsets.all(16),
      child: Row(children: [
        Expanded(
          child: Semantics(
            button: true,
            label: 'Lihat detail ${barang.nama}',
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () => Navigator.of(context)
                  .push(MaterialPageRoute(builder: (_) => BarangDetailPage(barangId: barang.id))),
              child: Row(children: [
                IconTile(icon: Barang.iconFor(barang.kategori), size: 44, radius: 15, iconSize: 20, background: AppColors.placeholder),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(barang.nama, style: T.s(15, weight: T.w600, height: 24, spacing: -.2)),
                    Text(barang.kategori, style: T.s(11, color: AppColors.subtle, height: 20)),
                  ]),
                ),
                Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Text.rich(TextSpan(children: [
                    TextSpan(text: '${barang.jumlah} ', style: T.s(13, weight: T.w500, height: 24)),
                    TextSpan(text: 'unit', style: T.s(10, color: AppColors.subtle)),
                  ])),
                  const SizedBox(height: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: rusak ? Colors.white : AppColors.soft,
                      borderRadius: BorderRadius.circular(99),
                      border: Border.all(color: rusak ? const Color(0xFFA9A9A9) : Colors.transparent),
                    ),
                    child: Text(barang.kondisi,
                        style: T.s(10, color: rusak ? AppColors.toast : AppColors.inkMuted, height: 16)),
                  ),
                ]),
              ]),
            ),
          ),
        ),
        const SizedBox(width: 12),
        CircleIconButton(
          icon: 'pencil',
          size: 36,
          iconSize: 16,
          label: 'Ubah ${barang.nama}',
          background: Colors.white,
          foreground: AppColors.subtle,
          onPressed: () =>
              Navigator.of(context).push(MaterialPageRoute(builder: (_) => BarangFormPage(barangId: barang.id))),
        ),
      ]),
    );
  }
}

class _NoAccess extends StatelessWidget {
  const _NoAccess();
  @override
  Widget build(BuildContext context) {
    final signedIn = AppScope.of(context).signedIn;
    return EmptyState(
      icon: 'box',
      title: signedIn ? 'Hubungkan akunmu dulu.' : 'Barangmu, ruang pribadimu.',
      message: signedIn
          ? 'Catatan barang tersedia setelah pemilik menghubungkan akunmu sebagai penghuni aktif.'
          : 'Masuk ke akun yang terhubung sebagai penghuni untuk melihat catatan barang pribadi.',
      action: PillButton(label: 'Lihat Kos Saya', onPressed: () => AppScope.read(context).goTab(2)),
    );
  }
}
