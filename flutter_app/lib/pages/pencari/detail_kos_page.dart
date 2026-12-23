import 'package:flutter/material.dart';

import '../../app/app_state.dart';
import '../../app/theme.dart';
import '../../database/db_helper.dart';
import '../../database/pengajuan_dao.dart';
import '../../utils/clock.dart';
import '../../widgets/form_fields.dart';
import '../../models/kos.dart';
import '../../models/ulasan.dart';
import '../../models/user.dart';
import '../../utils/formatters.dart';
import '../../utils/validators.dart';
import '../../widgets/actions.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/common.dart';
import '../../widgets/data_loader.dart';
import '../../widgets/kos_cards.dart';
import '../../widgets/kos_image.dart';
import '../../widgets/map_widgets.dart';
import '../../widgets/sheet.dart';
import 'contact_sheet.dart';
import 'detail_gallery.dart';
import 'detail_reviews.dart';
import 'detail_section.dart';
import 'pengajuan_sheet.dart';

/// Maksimal empat kos lain untuk bagian bawah Detail Kos; kota yang sama
/// didahulukan, sisanya mengikuti urutan nama dari database.
List<KosListing> otherListings(List<KosListing> all, Kos current) {
  final rest = all.where((l) => l.kos.id != current.id);
  return [
    ...rest.where((l) => l.kos.kota == current.kota),
    ...rest.where((l) => l.kos.kota != current.kota),
  ].take(4).toList();
}

class _DetailData {
  const _DetailData(this.start, this.months, this.listing, this.reviews, this.saved, this.others, this.othersFav);

  /// Periode yang dipakai saat data ini dimuat.
  final String start;
  final int months;
  final KosListing listing;
  final List<Ulasan> reviews;
  final bool saved;
  final List<KosListing> others;
  final Set<int> othersFav;
}

/// Detail Kos (CRI-4, CRI-8, CRI-11): isi dan desain yang disetujui tanpa
/// kalkulasi biaya; CTA Hubungi WhatsApp.
class DetailKosPage extends StatefulWidget {
  const DetailKosPage({super.key, required this.kosId, this.startDate, this.months = 1});
  final int kosId;
  final String? startDate;
  final int months;
  @override
  State<DetailKosPage> createState() => _DetailKosPageState();
}

class _DetailKosPageState extends State<DetailKosPage> {
  late String _start = widget.startDate ?? Clock.today();
  late int _months = widget.months;
  String get _end => Clock.addMonths(_start, _months);
  final _reviewsKey = GlobalKey();
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Gulir ke bagian ulasan. Karena daftar bersifat lazy, bagian ulasan
  /// mungkin belum dibangun; gulir bertahap sampai konteksnya tersedia.
  Future<void> _jumpToReviews() async {
    final reduce = MediaQuery.disableAnimationsOf(context);
    for (var i = 0; i < 30 && _reviewsKey.currentContext == null && _scroll.hasClients; i++) {
      final pos = _scroll.position;
      if (pos.pixels >= pos.maxScrollExtent) break;
      _scroll.jumpTo((pos.pixels + pos.viewportDimension).clamp(0.0, pos.maxScrollExtent));
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
    }
    final ctx = _reviewsKey.currentContext;
    if (ctx != null && ctx.mounted) {
      await Scrollable.ensureVisible(ctx, duration: reduce ? Duration.zero : const Duration(milliseconds: 400));
    }
  }

  Future<_DetailData> _load() async {
    final db = AppDatabase.instance;
    final user = AppScope.read(context).user;
    final start = _start;
    final months = _months;
    final end = _end;
    final listing = await db.kos.publicDetail(widget.kosId, start: start, end: end);
    // Future.wait meneruskan error aslinya (mis. SessionInvalid) ke DataLoader.
    final parts = await Future.wait<Object>([
      db.ulasan.forKos(widget.kosId),
      if (user != null && user.isPencari) db.favorit.kosIds(user.id) else Future.value(<int>{}),
      db.kos.searchable(start: start, end: end),
    ]);
    final reviews = parts[0] as List<Ulasan>;
    final favs = parts[1] as Set<int>;
    final others = otherListings(parts[2] as List<KosListing>, listing.kos);
    return _DetailData(start, months, listing, reviews, favs.contains(widget.kosId), others, favs);
  }

  @override
  Widget build(BuildContext context) {
    final user = AppScope.of(context).user;
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: DataLoader<_DetailData>(
          load: _load,
          deps: [user?.id, widget.kosId, _start, _months],
          keepOnDepsChange: true,
          deniedBuilder: (context, error) => _Unavailable(message: error.message),
          builder: (context, data) => _content(context, data, user),
        ),
      ),
    );
  }

  Widget _header(BuildContext context, {VoidCallback? onMenu}) => SizedBox(
        height: 71,
        child: Padding(
          padding: EdgeInsets.fromLTRB(gutter(context), 4, gutter(context), 12),
          child: Row(children: [
            CircleIconButton(
              icon: 'back',
              label: 'Kembali',
              background: AppColors.card,
              onPressed: () => Navigator.of(context).maybePop(),
            ),
            Expanded(
              child: Semantics(
                header: true,
                child: Text('Detail kos', textAlign: TextAlign.center, style: T.s(17, weight: T.w600, height: 24, spacing: -.3)),
              ),
            ),
            SizedBox(
              width: 44,
              child: onMenu == null
                  ? null
                  : IconButton(
                      tooltip: 'Info kos lainnya',
                      onPressed: onMenu,
                      icon: const Icon(Icons.more_vert, size: 20, color: AppColors.ink),
                    ),
            ),
          ]),
        ),
      );

  Widget _content(BuildContext context, _DetailData data, AppUser? user) {
    final listing = data.listing;
    final kos = listing.kos;
    // Ketersediaan periode lama tidak boleh tampil untuk periode yang baru.
    final loadingPeriod = data.start != _start || data.months != _months;
    return Column(
      children: [
        _header(context, onMenu: () => showAppSheet<void>(
              context,
              title: 'Tentang kos',
              builder: (_) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(kos.nama, style: T.s(14, weight: T.w600, color: AppColors.ink)),
                Text(kos.locationLabel),
                const SizedBox(height: 12),
                Text(kos.description),
                const SizedBox(height: 16),
                Text('Referensi kos: KOS-${kos.id.toString().padLeft(4, '0')}', style: T.s(12, color: AppColors.inkMuted)),
              ]),
            )),
        Expanded(
          // ListView (lazy) menggantikan SingleChildScrollView: bagian di luar
          // layar (peta, galeri, ulasan, kos lain) baru dibangun & digambar
          // saat mendekati viewport sehingga scroll tidak berat.
          child: ListView(
            controller: _scroll,
            padding: const EdgeInsets.only(bottom: 32),
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: RepaintBoundary(
                  child: _Hero(
                    kos: kos,
                    saved: data.saved,
                    onFavorite: () => toggleFavorite(context, kos.id),
                  ),
                ),
              ),
              Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: _StatsRow(listing: listing, loading: loadingPeriod)),
              for (final section in [
                _aboutSection(context, data),
                _facilitySection(listing),
                _roomsSection(context, listing, loading: loadingPeriod),
                _gallerySection(context, kos),
                _nearbySection(kos),
                _locationSection(kos),
                _ownerSection(context, listing),
                ReviewsSection(
                  key: _reviewsKey,
                  kos: kos,
                  reviews: data.reviews,
                  average: listing.ratingAvg,
                  user: user,
                ),
                const _FaqSection(),
                _othersSection(context, data),
              ])
                Padding(padding: EdgeInsets.symmetric(horizontal: gutter(context)), child: section),
            ],
          ),
        ),
        _Footer(
          price: listing.minPrice,
          loading: loadingPeriod,
          onContact: () => showContactSheet(context, kos: kos, ownerNama: listing.ownerNama),
        ),
      ],
    );
  }

  Widget _aboutSection(BuildContext context, _DetailData data) {
    final listing = data.listing;
    final rating = listing.ratingAvg;
    // Kamar mandi dibaca dari kamar kosong; tanpa kamar kosong tidak diketahui.
    final km = {for (final r in listing.emptyRooms) r.kmDalam ? 'Dalam' : 'Luar'};
    final bath = km.isEmpty ? '–' : km.length > 1 ? 'Dalam/Luar' : km.first;
    return DetailSection(children: [
      InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: _jumpToReviews,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 32),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const AppIcon('star', size: 16, filled: true, color: AppColors.ink),
            const SizedBox(width: 6),
            Text(rating == null ? 'Belum ada ulasan' : Fmt.rating(rating), style: T.s(13, weight: T.w600)),
            const SizedBox(width: 6),
            Text(listing.reviewCount > 0 ? '· ${listing.reviewCount} ulasan' : '· Jadilah yang pertama',
                style: T.s(13, color: AppColors.inkMuted)),
          ]),
        ),
      ),
      const SizedBox(height: 16),
      Wrap(spacing: 8, runSpacing: 8, children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(color: AppColors.muted, borderRadius: BorderRadius.circular(99)),
          child: Text('Kamar pribadi', style: T.s(11, weight: T.w500, color: AppColors.inkStrong, height: 16)),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(color: const Color(0xFFF7F7F7), borderRadius: BorderRadius.circular(99)),
          child: Text('Sewa bulanan', style: T.s(11, color: AppColors.inkMuted, height: 16)),
        ),
      ]),
      const SizedBox(height: 16),
      const SectionTitle('Kenalan dengan kos ini'),
      const SizedBox(height: 12),
      Text(listing.kos.description, style: T.s(14, color: AppColors.inkMuted, height: 24)),
      const SizedBox(height: 20),
      Container(
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(color: AppColors.muted, borderRadius: BorderRadius.circular(20)),
        child: IntrinsicHeight(
          child: Row(children: [
            for (final (i, item) in [
              ('bed', '1 orang', 'Kapasitas'),
              ('bath', bath, 'Kamar mandi'),
              ('list', listing.kos.luasKamar != null ? '${listing.kos.luasKamar} m²' : '–', 'Luas kamar'),
            ].indexed) ...[
              if (i > 0) const VerticalDivider(width: 1, color: Color(0xFFE5E5E5)),
              Expanded(
                child: Column(children: [
                  AppIcon(item.$1, color: AppColors.inkMuted),
                  const SizedBox(height: 8),
                  Text(item.$2, style: T.s(16, weight: T.w600, height: 24)),
                  Text(item.$3, style: T.s(10, color: AppColors.inkMuted, height: 16)),
                ]),
              ),
            ],
          ]),
        ),
      ),
    ]);
  }

  Widget _facilitySection(KosListing listing) {
    final all = listing.allFacilities;
    final ordered = Ref.roomFacilities.where(all.contains).toList();
    String label(String f) => switch (f) { 'AC' => 'AC kamar', 'Wi-Fi' => 'Wi-Fi bersama', _ => f };
    return DetailSection(children: [
      const SectionTitle('Biar ngekos makin nyaman'),
      const SizedBox(height: 4),
      Text('Fasilitas untuk hari-hari yang lebih praktis.', style: T.body()),
      const SizedBox(height: 16),
      if (ordered.isEmpty)
        Text('Fasilitas mengikuti kamar yang tersedia. Tanyakan ke pengelola.', style: T.body())
      else
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisSpacing: 8,
          mainAxisSpacing: 8,
          childAspectRatio: 2.3,
          children: [
            for (final f in ordered)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(color: AppColors.muted, borderRadius: BorderRadius.circular(18)),
                child: Row(children: [
                  AppIcon(AppIcon.forFacility(f), size: 21, color: AppColors.inkStrong),
                  const SizedBox(width: 10),
                  Expanded(child: Text(label(f), style: T.s(12, color: AppColors.secondary, height: 20))),
                ]),
              ),
          ],
        ),
    ]);
  }

  Widget _roomsSection(BuildContext context, KosListing listing, {required bool loading}) {
    final rooms = listing.emptyRooms;
    return DetailSection(children: [
      Row(children: [
        const Expanded(child: SectionTitle('Pilih kamar yang pas')),
        Text(loading ? 'Memuat…' : '${rooms.length} tersedia', style: T.s(11, color: AppColors.inkMuted)),
      ]),
      const SizedBox(height: 4),
      Text('Harga dan fasilitas bisa berbeda di setiap kamar.', style: T.body()),
      const SizedBox(height: 16),
      DateField(label: 'Tanggal mulai sewa', value: _start, first: Clock.today(), last: PengajuanInput.latestDate,
        onChanged: (v) => setState(() => _start = v)),
      const SizedBox(height: 12),
      SelectField<int>(label: 'Durasi sewa', value: _months,
        options: [for (var i = 1; i <= 12; i++) SelectOption(i, '$i bulan')],
        onChanged: (v) => setState(() => _months = v ?? 1)),
      Text('Sampai ${Fmt.date(_end)} (check-out). Tersedia sesuai jadwal; check-in hanya setelah kamar benar-benar kosong.', style: T.body()),
      const SizedBox(height: 16),
      if (loading)
        const LoadingView()
      else if (rooms.isEmpty)
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: AppColors.muted, borderRadius: BorderRadius.circular(20)),
          child: Text('Belum ada kamar tersedia sepanjang periode ini. Coba tanggal atau durasi lain.',
              style: T.body()),
        )
      else
        for (final room in rooms)
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: AppColors.muted, borderRadius: BorderRadius.circular(22)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text('Kamar ${room.nomor}', style: T.s(16, weight: T.w600, height: 24))),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(99)),
                  child: Text(room.tipe, style: T.s(10, color: AppColors.secondary, height: 16)),
                ),
              ]),
              const SizedBox(height: 8),
              Text.rich(TextSpan(children: [
                TextSpan(text: Fmt.rupiah(room.harga), style: T.s(19, weight: T.w600, height: 24, spacing: -.5)),
                TextSpan(text: ' / bulan', style: T.s(11, color: AppColors.inkMuted)),
              ])),
              const SizedBox(height: 12),
              Wrap(spacing: 6, runSpacing: 6, children: [
                for (final f in room.fasilitas)
                  SoftBadge(f, background: Colors.transparent, color: AppColors.secondary, border: const Color(0xFFE3E3E3)),
              ]),
              const SizedBox(height: 16),
              Text(room.biaya.summary(room.harga, _months), style: T.body()),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(
                  child: PillButton(
                    label: 'Tanyakan',
                    icon: 'chat',
                    variant: PillVariant.secondary,
                    expand: true,
                    height: 44,
                    fontSize: 12,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    semanticLabel: 'Tanyakan kamar ${room.nomor} lewat WhatsApp',
                    onPressed: () =>
                        showContactSheet(context, kos: listing.kos, ownerNama: listing.ownerNama, room: room),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: PillButton(
                    label: 'Ajukan sewa',
                    icon: 'check',
                    expand: true,
                    height: 44,
                    fontSize: 12,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    semanticLabel: 'Ajukan sewa kamar ${room.nomor}',
                    onPressed: () => startRentalRequest(context, listing, room, startDate: _start, months: _months),
                  ),
                ),
              ]),
            ]),
          ),
    ]);
  }

  Widget _gallerySection(BuildContext context, Kos kos) {
    final photos = galleryFor(kos);
    return DetailSection(children: [
      Row(children: [
        const Expanded(child: SectionTitle('Lihat sudut kamarnya')),
        Text('${photos.length} foto', style: T.s(11, color: AppColors.inkMuted)),
      ]),
      const SizedBox(height: 16),
      Row(children: [
        for (var i = 0; i < photos.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: Semantics(
              button: true,
              label: 'Buka foto: ${photos[i].label}',
              child: GestureDetector(
                onTap: () => showGallery(context, kos.nama, photos, i),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(17),
                  child: AspectRatio(aspectRatio: .85, child: KosImage(path: photos[i].path)),
                ),
              ),
            ),
          ),
        ],
      ]),
      const SizedBox(height: 8),
      Text(
        photos.any((p) => p.fromOwner)
            ? 'Foto pertama dari pengelola; foto lainnya hanya ilustrasi.'
            : 'Foto ilustrasi kamar; bukan foto unit yang ditawarkan.',
        style: T.s(10, color: AppColors.faint, height: 16)),
    ]);
  }

  Widget _nearbySection(Kos kos) => DetailSection(children: [
        const SectionTitle('Di sekitar kos'),
        const SizedBox(height: 8),
        Row(children: [
          const AppIcon('pin', size: 16, color: AppColors.inkMuted),
          const SizedBox(width: 6),
          Expanded(child: Text(kos.locationLabel, style: T.s(13, color: AppColors.inkMuted, height: 20))),
        ]),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: AppColors.muted, borderRadius: BorderRadius.circular(22)),
          child: Row(children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(color: Colors.white.withValues(alpha: .8), shape: BoxShape.circle),
              child: const Center(child: AppIcon('leaf', size: 28, color: AppColors.inkStrong)),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                'Tanyakan jarak ke kampus, tempat makan, dan laundry terdekat saat menghubungi pengelola. Survei langsung membantu mengenal lingkungannya.',
                style: T.body(),
              ),
            ),
          ]),
        ),
        const SizedBox(height: 8),
        Text('Informasi lingkungan perlu dikonfirmasi ke pengelola.', style: T.s(10, color: AppColors.faint, height: 16)),
      ]);

  Widget _locationSection(Kos kos) => DetailSection(children: [
        const SectionTitle('Temukan lokasinya'),
        const SizedBox(height: 8),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Padding(padding: EdgeInsets.only(top: 4), child: AppIcon('pin', size: 16, color: AppColors.inkMuted)),
          const SizedBox(width: 8),
          Expanded(child: Text(kos.alamat, style: T.body())),
        ]),
        const SizedBox(height: 16),
        KosLocationMap(latitude: kos.latitude, longitude: kos.longitude),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: PillButton(
            label: 'Buka di Google Maps',
            icon: 'pin',
            variant: PillVariant.secondary,
            height: 44,
            fontSize: 12,
            expand: true,
            onPressed: () => openExternal(mapsUrl(kos.latitude, kos.longitude), failMessage: 'Google Maps tidak dapat dibuka.'),
          ),
        ),
      ]);

  Widget _ownerSection(BuildContext context, KosListing listing) => DetailSection(children: [
        const SectionTitle('Tanya langsung pengelolanya'),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: AppColors.muted, borderRadius: BorderRadius.circular(22)),
          child: Row(children: [
            InitialsAvatar(name: listing.ownerNama, background: const Color(0xFFE8E8E8)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(listing.ownerNama, style: T.s(15, weight: T.w600, height: 24)),
                Text('Pengelola ${listing.kos.nama}', style: T.s(11, color: AppColors.inkMuted, height: 20)),
              ]),
            ),
            PillButton(
              label: 'Tanya',
              variant: PillVariant.light,
              height: 44,
              fontSize: 12,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              onPressed: () => _askTopics(context, listing),
            ),
          ]),
        ),
      ]);

  void _askTopics(BuildContext context, KosListing listing) {
    showAppSheet<void>(
      context,
      title: 'Tanya ${listing.ownerNama}',
      builder: (ctx) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Mau tanya apa tentang ${listing.kos.nama}?'),
        const SizedBox(height: 16),
        for (final (topic, phrase) in const [
          ('Jadwalkan survei', 'jadwal survei kamar'),
          ('Aturan hewan peliharaan', 'aturan membawa hewan peliharaan'),
          ('Sewa dan tanggal masuk', 'ketentuan sewa dan tanggal masuk'),
        ])
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Material(
              color: AppColors.muted,
              borderRadius: BorderRadius.circular(16),
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () {
                  Navigator.of(ctx).pop();
                  showContactSheet(context, kos: listing.kos, ownerNama: listing.ownerNama, topic: phrase);
                },
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Align(alignment: Alignment.centerLeft, child: Text(topic, style: T.s(13, color: AppColors.inkStrong))),
                  ),
                ),
              ),
            ),
          ),
        const SizedBox(height: 8),
        Text('Pertanyaan dikirim lewat WhatsApp pengelola. Tidak ada booking otomatis.', style: T.s(11, height: 20)),
      ]),
    );
  }

  Widget _othersSection(BuildContext context, _DetailData data) => DetailSection(
        border: false,
        padding: const EdgeInsets.only(top: 24),
        children: [
          const SectionTitle('Kos lain yang bisa kamu lirik'),
          const SizedBox(height: 4),
          Text('Siapa tahu, yang ini juga cocok.', style: T.body()),
          const SizedBox(height: 16),
          if (data.others.isEmpty)
            Text('Belum ada kos lain dengan kamar tersedia pada periode ini.', style: T.body())
          else
            for (final l in data.others) ...[
              KosCard(
                listing: l,
                saved: data.othersFav.contains(l.kos.id),
                onOpen: () => Navigator.of(context)
                    .pushReplacement(MaterialPageRoute(
                        builder: (_) => DetailKosPage(kosId: l.kos.id, startDate: _start, months: _months))),
                onFavorite: () => toggleFavorite(context, l.kos.id),
              ),
              const SizedBox(height: 12),
            ],
        ],
      );
}

class _Hero extends StatelessWidget {
  const _Hero({required this.kos, required this.saved, required this.onFavorite});
  final Kos kos;
  final bool saved;
  final VoidCallback onFavorite;
  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(29),
      child: AspectRatio(
        aspectRatio: .826,
        child: Stack(fit: StackFit.expand, children: [
          ColoredBox(color: const Color(0xFFE5E5E5), child: KosImage(path: kos.fotoPath, semanticLabel: 'Foto kamar ${kos.nama}')),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.bottomCenter,
                end: Alignment.topCenter,
                colors: [Color(0xD9171717), Color(0x00000000)],
                stops: [0, .5],
              ),
            ),
          ),
          Positioned(top: 14, right: 14, child: HeartButton(saved: saved, onPressed: onFavorite, name: kos.nama, onPhoto: true, iconSize: 24)),
          Positioned(
            left: 20,
            right: 20,
            bottom: 24,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 290),
                child: Text(kos.cardTitle, style: T.s(34, weight: T.w600, color: Colors.white, height: 35, spacing: -1.1)),
              ),
              const SizedBox(height: 8),
              Text(kos.locationLabel, style: T.s(13, color: Colors.white.withValues(alpha: .9), height: 20)),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _StatsRow extends StatelessWidget {
  const _StatsRow({required this.listing, required this.loading});
  final KosListing listing;
  final bool loading;
  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 390;
    final kos = listing.kos;
    Widget col(Widget value, String label) => Expanded(
          child: Column(children: [
            SizedBox(height: 40, child: Center(child: value)),
            const SizedBox(height: 4),
            Text(label, style: T.s(12, height: 20)),
          ]),
        );
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 4),
      padding: EdgeInsets.symmetric(vertical: wide ? 24 : 20),
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.borderCard))),
      child: Row(children: [
        col(
          Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
            Text(kos.luasKamar?.toString() ?? '–', style: T.s(31, weight: T.w500, height: 40, spacing: -1)),
            const SizedBox(width: 4),
            Text('m²', style: T.s(12, color: AppColors.subtle2)),
          ]),
          'Luas kamar',
        ),
        col(Text(loading ? '–' : Fmt.twoDigits(listing.emptyRooms.length), style: T.s(31, weight: T.w500, height: 40, spacing: -1)), 'Kamar tersedia'),
        col(
          Tooltip(
            message: 'Kos ${kos.jenis.toLowerCase()}',
            child: AppIcon(AppIcon.forKosType(kos.jenis), size: 32, semanticLabel: 'Kos ${kos.jenis.toLowerCase()}'),
          ),
          'Tipe kos',
        ),
      ]),
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer({required this.price, required this.loading, required this.onContact});
  final int? price;
  final bool loading;
  final VoidCallback onContact;
  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 390;
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Container(
      color: Colors.white.withValues(alpha: .95),
      padding: EdgeInsets.fromLTRB(gutter(context), 12, gutter(context), bottom > 22 ? bottom : 22),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(loading ? 'Memuat…' : price == null ? 'Kamar penuh' : Fmt.rupiah(price!),
                  style: T.s(wide ? 28 : 22, weight: T.w700, height: 32, spacing: -1)),
            ),
            Text(price == null && !loading ? 'Tanyakan ketersediaan' : 'per bulan', style: T.s(12, color: AppColors.subtle2, height: 16)),
          ]),
        ),
        const SizedBox(width: 12),
        ConstrainedBox(
          constraints: BoxConstraints(maxWidth: wide ? 180 : 155),
          child: PillButton(
            label: 'Hubungi WhatsApp',
            semanticLabel: 'Hubungi pemilik via WhatsApp',
            height: 56,
            fontSize: wide ? 15 : 13,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            onPressed: onContact,
          ),
        ),
      ]),
    );
  }
}

class _Unavailable extends StatelessWidget {
  const _Unavailable({required this.message});
  final String message;
  @override
  Widget build(BuildContext context) => Column(children: [
        Padding(
          padding: EdgeInsets.fromLTRB(gutter(context), 4, gutter(context), 12),
          child: Row(children: [
            CircleIconButton(icon: 'back', label: 'Kembali', background: AppColors.card, onPressed: () => Navigator.of(context).maybePop()),
          ]),
        ),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: gutter(context)),
          child: EmptyState(
            icon: 'house',
            title: 'Kos tidak tersedia.',
            message: message,
            action: PillButton(label: 'Kembali', onPressed: () => Navigator.of(context).maybePop()),
          ),
        ),
      ]);
}

class _FaqSection extends StatelessWidget {
  const _FaqSection();
  static const _items = [
    ('Minimal sewa berapa lama?', 'Minimal sewa umumnya 1 bulan. Perpanjangan, ketersediaan kamar, dan tanggal masuk perlu dikonfirmasi ke pengelola.'),
    ('Apa saja yang sudah termasuk?', 'Sewa mencakup kamar sesuai fasilitas yang tercantum. Tanyakan rincian listrik, air, parkir, dan layanan tambahan saat survei.'),
    ('Boleh membawa hewan peliharaan?', 'Aturan hewan peliharaan mengikuti kebijakan pengelola. Konfirmasikan jenis hewan dan kebutuhannya sebelum memutuskan sewa.'),
    ('Bagaimana cara survei kos?', 'Hubungi pengelola via WhatsApp untuk menanyakan kamar dan menyepakati waktu survei. Tidak ada booking otomatis di aplikasi.'),
  ];
  @override
  Widget build(BuildContext context) => DetailSection(children: [
          const SectionTitle('Sebelum kamu pindah'),
          const SizedBox(height: 12),
          for (var i = 0; i < _items.length; i++) ...[
            if (i > 0) const Divider(color: AppColors.borderCard),
            Theme(
              data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                tilePadding: EdgeInsets.zero,
                childrenPadding: const EdgeInsets.only(bottom: 12),
                expandedAlignment: Alignment.centerLeft,
                shape: const Border(),
                collapsedShape: const Border(),
                iconColor: AppColors.inkMuted,
                collapsedIconColor: AppColors.inkMuted,
                title: Text(_items[i].$1, style: T.s(13, weight: T.w500, height: 20)),
                children: [Text(_items[i].$2, style: T.body())],
              ),
            ),
          ],
      ]);
}
