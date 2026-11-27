import 'package:flutter/material.dart';

import '../../app/app_state.dart';
import '../../app/theme.dart';
import '../../database/app_exception.dart';
import '../../database/db_helper.dart';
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

class _DetailData {
  const _DetailData(this.listing, this.reviews, this.saved, this.others, this.othersFav);
  final KosListing listing;
  final List<Ulasan> reviews;
  final bool saved;
  final List<KosListing> others;
  final Set<int> othersFav;
}

/// Detail Kos (CRI-4, CRI-8, CRI-11): isi dan desain yang disetujui tanpa
/// kalkulasi biaya; CTA Hubungi WhatsApp.
class DetailKosPage extends StatefulWidget {
  const DetailKosPage({super.key, required this.kosId});
  final int kosId;
  @override
  State<DetailKosPage> createState() => _DetailKosPageState();
}

class _DetailKosPageState extends State<DetailKosPage> {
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
    final listing = await db.kos.publicDetail(widget.kosId);
    final reviews = await db.ulasan.forKos(widget.kosId);
    final favs = user != null && user.isPencari ? await db.favorit.kosIds(user.id) : <int>{};
    final others = (await db.kos.searchable()).where((l) => l.kos.id != widget.kosId).toList();
    return _DetailData(listing, reviews, favs.contains(widget.kosId), others, favs);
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
          deps: [user?.id, widget.kosId],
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
              Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: _StatsRow(listing: listing)),
              for (final section in [
                _aboutSection(context, data),
                _facilitySection(listing),
                _roomsSection(context, listing),
                _gallerySection(context, kos),
                _nearbySection(kos),
                _locationSection(kos),
                _ownerSection(context, listing),
                _ReviewsSection(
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
          onContact: () => showContactSheet(context, kos: kos, ownerNama: listing.ownerNama),
        ),
      ],
    );
  }

  Widget _section({required List<Widget> children, bool border = true, EdgeInsets? padding}) => Container(
        padding: padding ?? const EdgeInsets.symmetric(vertical: 24),
        decoration: BoxDecoration(border: border ? const Border(bottom: BorderSide(color: AppColors.borderCard)) : null),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: children),
      );

  Widget _aboutSection(BuildContext context, _DetailData data) {
    final listing = data.listing;
    final rating = listing.ratingAvg;
    final anyKmDalam = listing.emptyRooms.any((r) => r.kmDalam);
    return _section(children: [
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
              ('bath', anyKmDalam ? 'Dalam' : 'Luar', 'Kamar mandi'),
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
    return _section(children: [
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

  Widget _roomsSection(BuildContext context, KosListing listing) {
    final rooms = listing.emptyRooms;
    return _section(children: [
      Row(children: [
        const Expanded(child: SectionTitle('Pilih kamar yang pas')),
        Text('${rooms.length} tersedia', style: T.s(11, color: AppColors.inkMuted)),
      ]),
      const SizedBox(height: 4),
      Text('Harga dan fasilitas bisa berbeda di setiap kamar.', style: T.body()),
      const SizedBox(height: 16),
      if (rooms.isEmpty)
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: AppColors.muted, borderRadius: BorderRadius.circular(20)),
          child: Text('Semua kamar sedang terisi. Hubungi pengelola untuk menanyakan ketersediaan berikutnya.',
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
              PillButton(
                label: 'Tanyakan kamar ini',
                icon: 'chat',
                variant: PillVariant.secondary,
                expand: true,
                height: 44,
                fontSize: 12,
                onPressed: () =>
                    showContactSheet(context, kos: listing.kos, ownerNama: listing.ownerNama, room: room),
              ),
            ]),
          ),
    ]);
  }

  Widget _gallerySection(BuildContext context, Kos kos) {
    final photos = galleryFor(kos);
    return _section(children: [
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
              label: 'Buka foto: ${photos[i].$2}',
              child: GestureDetector(
                onTap: () => showGallery(context, kos.nama, photos, i),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(17),
                  child: AspectRatio(aspectRatio: .85, child: KosImage(path: photos[i].$1)),
                ),
              ),
            ),
          ),
        ],
      ]),
      const SizedBox(height: 8),
      Text('Foto ilustrasi kamar; bukan foto unit yang ditawarkan.', style: T.s(10, color: AppColors.faint, height: 16)),
    ]);
  }

  Widget _nearbySection(Kos kos) => _section(children: [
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

  Widget _locationSection(Kos kos) => _section(children: [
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

  Widget _ownerSection(BuildContext context, KosListing listing) => _section(children: [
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

  Widget _othersSection(BuildContext context, _DetailData data) => _section(
        border: false,
        padding: const EdgeInsets.only(top: 24),
        children: [
          const SectionTitle('Kos lain yang bisa kamu lirik'),
          const SizedBox(height: 4),
          Text('Siapa tahu, yang ini juga cocok.', style: T.body()),
          const SizedBox(height: 16),
          if (data.others.isEmpty)
            Text('Belum ada kos lain dengan kamar kosong.', style: T.body())
          else
            for (final l in data.others) ...[
              KosCard(
                listing: l,
                saved: data.othersFav.contains(l.kos.id),
                onOpen: () => Navigator.of(context)
                    .pushReplacement(MaterialPageRoute(builder: (_) => DetailKosPage(kosId: l.kos.id))),
                onFavorite: () => toggleFavorite(context, l.kos.id),
              ),
              const SizedBox(height: 12),
            ],
        ],
      );
}

/// Foto galeri: foto utama kos + foto ilustrasi lain (maks. 3).
List<(String?, String)> galleryFor(Kos kos) {
  const labels = ['Kamar utama', 'Sudut belajar', 'Sudut kamar'];
  final paths = <String?>[kos.fotoPath];
  for (final key in KosImage.assetKeys) {
    final p = 'asset:$key';
    if (paths.length < 3 && p != kos.fotoPath) paths.add(p);
  }
  return [for (var i = 0; i < paths.length; i++) (paths[i], labels[i])];
}

/// Galeri bottom sheet varian foto tanpa handle (design.md "Dialog").
void showGallery(BuildContext context, String kosName, List<(String?, String)> photos, int initial) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppColors.card,
    barrierColor: const Color(0x661A1A1A),
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(32))),
    clipBehavior: Clip.antiAlias,
    builder: (_) => _Gallery(kosName: kosName, photos: photos, initial: initial),
  );
}

class _Gallery extends StatefulWidget {
  const _Gallery({required this.kosName, required this.photos, required this.initial});
  final String kosName;
  final List<(String?, String)> photos;
  final int initial;
  @override
  State<_Gallery> createState() => _GalleryState();
}

class _GalleryState extends State<_Gallery> {
  late int _index = widget.initial;
  late final PageController _page = PageController(initialPage: widget.initial);

  @override
  void dispose() {
    _page.dispose();
    super.dispose();
  }

  void _go(int index) {
    final n = widget.photos.length;
    final next = (index + n) % n;
    if (MediaQuery.disableAnimationsOf(context)) {
      _page.jumpToPage(next);
    } else {
      _page.animateToPage(next, duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
    }
  }

  @override
  Widget build(BuildContext context) {
    final photos = widget.photos;
    final bottom = MediaQuery.paddingOf(context).bottom;
    final height = MediaQuery.sizeOf(context).height * .52;
    return SingleChildScrollView(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        SizedBox(
          height: height.clamp(240, 460),
          child: Stack(children: [
            PageView.builder(
              controller: _page,
              itemCount: photos.length,
              onPageChanged: (i) => setState(() => _index = i),
              itemBuilder: (_, i) => KosImage(path: photos[i].$1, semanticLabel: photos[i].$2),
            ),
            Positioned(
              left: 20,
              top: 20,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0x59262626),
                  borderRadius: BorderRadius.circular(99),
                  border: Border.all(color: Colors.white.withValues(alpha: .25)),
                ),
                child: Text('${Fmt.twoDigits(_index + 1)} / ${Fmt.twoDigits(photos.length)}',
                    style: T.s(11, weight: T.w500, color: Colors.white, height: 20)),
              ),
            ),
            Positioned(
              right: 16,
              top: 16,
              child: CircleIconButton(
                icon: 'close',
                size: 40,
                iconSize: 16,
                label: 'Tutup',
                background: Colors.white.withValues(alpha: .8),
                border: const Color(0xFFE9E9E9),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
          ]),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(20, 20, 20, bottom > 28 ? bottom : 28),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('SUDUT KAMAR', style: T.s(10, weight: T.w500, color: const Color(0xFF909090), spacing: 1.8, height: 16)),
            const SizedBox(height: 6),
            Row(children: [
              Expanded(child: Text(photos[_index].$2, style: T.s(26, weight: T.w500, color: AppColors.toast, height: 32, spacing: -.8))),
              CircleIconButton(
                icon: 'back',
                size: 40,
                iconSize: 16,
                label: 'Foto sebelumnya',
                background: Colors.white,
                border: AppColors.border,
                onPressed: () => _go(_index - 1),
              ),
              const SizedBox(width: 8),
              CircleIconButton(
                icon: 'arrow',
                size: 40,
                iconSize: 16,
                label: 'Foto berikutnya',
                background: AppColors.inkStrong,
                foreground: Colors.white,
                onPressed: () => _go(_index + 1),
              ),
            ]),
            const SizedBox(height: 4),
            Text(widget.kosName, style: T.s(12, color: const Color(0xFF909090), height: 20)),
            const SizedBox(height: 20),
            Row(children: [
              for (var i = 0; i < photos.length; i++)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Semantics(
                    button: true,
                    selected: i == _index,
                    label: 'Tampilkan ${photos[i].$2}',
                    excludeSemantics: true,
                    child: GestureDetector(
                      onTap: () => _go(i),
                      child: Container(
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(13),
                          border: Border.all(color: i == _index ? AppColors.secondary : Colors.transparent, width: 2),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(9),
                          child: SizedBox(width: 60, height: 48, child: KosImage(path: photos[i].$1)),
                        ),
                      ),
                    ),
                  ),
                ),
            ]),
            const SizedBox(height: 16),
            Text('Foto ilustrasi kamar kos · Sumber di catatan aset', style: T.s(10, color: AppColors.faint, height: 16)),
          ]),
        ),
      ]),
    );
  }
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
  const _StatsRow({required this.listing});
  final KosListing listing;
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
        col(Text(Fmt.twoDigits(listing.emptyRooms.length), style: T.s(31, weight: T.w500, height: 40, spacing: -1)), 'Kamar tersedia'),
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
  const _Footer({required this.price, required this.onContact});
  final int? price;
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
              child: Text(price == null ? 'Kamar penuh' : Fmt.rupiah(price!),
                  style: T.s(wide ? 28 : 22, weight: T.w700, height: 32, spacing: -1)),
            ),
            Text(price == null ? 'Tanyakan ketersediaan' : 'per bulan', style: T.s(12, color: AppColors.subtle2, height: 16)),
          ]),
        ),
        const SizedBox(width: 12),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 155),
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

/// Bagian ulasan: rata-rata dari tabel, ulasan sendiri dapat diubah/hapus.
class _ReviewsSection extends StatelessWidget {
  const _ReviewsSection({super.key, required this.kos, required this.reviews, required this.average, required this.user});
  final Kos kos;
  final List<Ulasan> reviews;
  final double? average;
  final AppUser? user;

  bool get _canReview => user != null && user!.isPencari && user!.id != kos.ownerId;

  Ulasan? get _own {
    for (final r in reviews) {
      if (r.userId == user?.id) return r;
    }
    return null;
  }

  Future<void> _edit(BuildContext context) async {
    final u = user;
    if (u == null) {
      await promptLogin(context, message: 'Masuk ke akun pencari untuk menulis ulasan tentang kos ini.');
      return;
    }
    if (!_canReview) {
      showToast('Ulasan hanya dapat ditulis oleh akun pencari kos.');
      return;
    }
    await showAppSheet<void>(
      context,
      title: _own != null ? 'Perbarui ceritamu' : 'Bagaimana pengalamanmu?',
      builder: (_) => _ReviewEditor(kos: kos, own: _own, userId: u.id),
    );
  }

  Future<void> _delete(BuildContext context) async {
    final u = user;
    if (u == null) return;
    final ok = await showConfirmSheet(
      context,
      title: 'Hapus ulasanmu?',
      object: SheetObjectCard(title: kos.nama, subtitle: 'Ulasan dan rating milikmu'),
      message: 'Ulasan dan ratingmu akan dihapus dari kos ini. Kamu bisa menulis ulasan baru nanti.',
      confirmLabel: 'Hapus ulasan',
    );
    if (!ok || !context.mounted) return;
    await runAction(context, () async {
      await AppDatabase.instance.ulasan.deleteOwn(u.id, kos.id);
      if (context.mounted) AppScope.read(context).bump();
      showToast('Ulasan dihapus.');
    });
  }

  @override
  Widget build(BuildContext context) {
    final own = _own;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 24),
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.borderCard))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Expanded(child: SectionTitle('Kata mereka yang singgah')),
          if (_canReview)
            PillButton(
              label: own != null ? 'Ubah ulasan' : 'Tulis ulasan',
              variant: PillVariant.secondary,
              height: 36,
              fontSize: 11,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              onPressed: () => _edit(context),
            ),
        ]),
        if (reviews.isEmpty)
          Container(
            margin: const EdgeInsets.only(top: 16),
            padding: const EdgeInsets.all(20),
            width: double.infinity,
            decoration: BoxDecoration(color: AppColors.muted, borderRadius: BorderRadius.circular(22)),
            child: Column(children: [
              const AppIcon('star', size: 24, color: AppColors.subtle2),
              const SizedBox(height: 8),
              Text('Belum ada ulasan', style: T.s(14, weight: T.w500)),
              const SizedBox(height: 4),
              Text('Punya pengalaman dengan kos ini? Ceritamu bisa membantu pencari berikutnya.',
                  textAlign: TextAlign.center, style: T.s(12, color: AppColors.inkMuted, height: 24)),
            ]),
          )
        else ...[
          Container(
            margin: const EdgeInsets.symmetric(vertical: 16),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(color: AppColors.muted, borderRadius: BorderRadius.circular(20)),
            child: Row(children: [
              Text(Fmt.rating(average ?? 0), style: T.s(32, weight: T.w500, height: 40, spacing: -1)),
              const SizedBox(width: 12),
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Semantics(
                  label: 'Rata-rata ${Fmt.rating(average ?? 0)} dari 5 bintang',
                  excludeSemantics: true,
                  child: Row(children: [
                    for (var i = 0; i < 5; i++)
                      Padding(
                        padding: const EdgeInsets.only(right: 2),
                        child: AppIcon('star',
                            size: 12,
                            filled: i < (average ?? 0).round(),
                            color: i < (average ?? 0).round() ? AppColors.ink : AppColors.starOff),
                      ),
                  ]),
                ),
                const SizedBox(height: 4),
                Text('Dari ${reviews.length} ulasan', style: T.s(11, color: AppColors.inkMuted)),
              ]),
            ]),
          ),
          for (var i = 0; i < reviews.length; i++) ...[
            if (i > 0) const Divider(color: AppColors.soft2),
            _ReviewTile(
              review: reviews[i],
              mine: reviews[i].userId == user?.id,
              onEdit: () => _edit(context),
              onDelete: () => _delete(context),
            ),
          ],
        ],
        if (!_canReview) ...[
          const SizedBox(height: 12),
          if (user == null)
            Row(children: [
              Text('Masuk ke akun untuk menulis ulasan.', style: T.s(11, color: AppColors.inkMuted)),
              TextLink(label: 'Masuk', onTap: () => _edit(context), color: AppColors.inkStrong),
            ])
          else
            Text(
              user!.id == kos.ownerId ? 'Pemilik tidak dapat mengulas kosnya sendiri.' : 'Ulasan hanya dapat ditulis oleh akun pencari kos.',
              style: T.s(11, color: AppColors.inkMuted),
            ),
        ],
        const SizedBox(height: 12),
        Text('Satu akun, satu ulasan per kos. Rating dihitung dari ulasan yang tersimpan.',
            style: T.s(10, color: AppColors.faint, height: 16)),
      ]),
    );
  }
}

class _ReviewTile extends StatelessWidget {
  const _ReviewTile({required this.review, required this.mine, required this.onEdit, required this.onDelete});
  final Ulasan review;
  final bool mine;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(
              width: 36,
              height: 36,
              decoration: const BoxDecoration(color: AppColors.placeholder, shape: BoxShape.circle),
              alignment: Alignment.center,
              child: Text(review.userNama.isEmpty ? '?' : review.userNama.substring(0, 1).toUpperCase(),
                  style: T.s(12, color: AppColors.secondary)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${review.userNama.split(' ').first}${mine ? ' · Ulasanmu' : ''}', style: T.s(13, weight: T.w600, height: 20)),
                Text(Fmt.date(review.dibuatPada), style: T.s(10, color: AppColors.subtle)),
              ]),
            ),
            Semantics(
              label: '${review.rating} dari 5 bintang',
              excludeSemantics: true,
              child: Row(children: [
                const AppIcon('star', size: 12, filled: true, color: AppColors.ink),
                const SizedBox(width: 4),
                Text('${review.rating}', style: T.s(12)),
              ]),
            ),
          ]),
          const SizedBox(height: 12),
          Text(review.komentar, style: T.body()),
          if (mine)
            Row(children: [
              TextLink(label: 'Ubah', onTap: onEdit, color: AppColors.ink),
              const SizedBox(width: 12),
              TextLink(label: 'Hapus', onTap: onDelete, color: AppColors.inkMuted),
            ]),
        ]),
      );
}

class _ReviewEditor extends StatefulWidget {
  const _ReviewEditor({required this.kos, required this.own, required this.userId});
  final Kos kos;
  final Ulasan? own;
  final int userId;
  @override
  State<_ReviewEditor> createState() => _ReviewEditorState();
}

class _ReviewEditorState extends State<_ReviewEditor> {
  late int _rating = widget.own?.rating ?? 0;
  late final _comment = TextEditingController(text: widget.own?.komentar ?? '');
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final error = V.rating(_rating == 0 ? null : _rating) ?? V.reviewComment(_comment.text);
    if (error != null) {
      setState(() => _error = 'Pilih 1–5 bintang dan tulis komentar minimal 5 karakter.');
      return;
    }
    setState(() => _busy = true);
    try {
      final created = await AppDatabase.instance.ulasan.save(widget.userId, widget.kos.id, _rating, _comment.text);
      if (!mounted) return;
      AppScope.read(context).bump();
      Navigator.of(context).pop();
      showToast(created ? 'Terima kasih sudah berbagi cerita.' : 'Ulasan diperbarui.');
    } on DataException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text.rich(TextSpan(children: [
        const TextSpan(text: 'Ulasan untuk '),
        TextSpan(text: widget.kos.nama, style: T.s(13, weight: T.w500, color: Colors.black)),
        const TextSpan(text: '. Satu akun, satu ulasan per kos.'),
      ]), style: T.s(13, color: AppColors.inkMuted, height: 24)),
      const SizedBox(height: 16),
      Text('Rating kamu', style: T.s(12, weight: T.w500, color: Colors.black)),
      const SizedBox(height: 8),
      Row(children: [
        for (var v = 1; v <= 5; v++)
          Semantics(
            button: true,
            selected: v == _rating,
            label: '$v bintang',
            excludeSemantics: true,
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: () => setState(() {
                _rating = v;
                _error = null;
              }),
              child: SizedBox(
                width: 44,
                height: 44,
                child: Center(
                  child: AppIcon('star', size: 28, filled: true, color: v <= _rating ? AppColors.inkStrong : const Color(0xFFCECECE)),
                ),
              ),
            ),
          ),
      ]),
      const SizedBox(height: 16),
      Text('Ceritakan pengalamanmu', style: T.s(12, weight: T.w500, color: Colors.black)),
      const SizedBox(height: 8),
      TextField(
        controller: _comment,
        minLines: 4,
        maxLines: 6,
        maxLength: 600,
        style: T.s(13, color: AppColors.ink, height: 24),
        decoration: fieldDecorationArea('Apa yang kamu suka atau perlu diketahui pencari lain?'),
        onChanged: (_) => setState(() => _error = null),
      ),
      if (_error != null) Semantics(liveRegion: true, child: Text(_error!, style: T.s(12, color: Colors.black, height: 20))),
      const SizedBox(height: 16),
      PillButton(
        label: widget.own != null ? 'Simpan perubahan' : 'Simpan ulasan',
        expand: true,
        loading: _busy,
        onPressed: _busy ? null : _save,
      ),
    ]);
  }
}

InputDecoration fieldDecorationArea(String hint) => InputDecoration(
      hintText: hint,
      hintStyle: T.s(13, color: AppColors.subtle2),
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.all(12),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: const BorderSide(color: AppColors.borderAction)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: const BorderSide(color: AppColors.borderAction)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: const BorderSide(color: Colors.black, width: 1.5)),
    );

class _FaqSection extends StatelessWidget {
  const _FaqSection();
  static const _items = [
    ('Minimal sewa berapa lama?', 'Minimal sewa umumnya 1 bulan. Perpanjangan, ketersediaan kamar, dan tanggal masuk perlu dikonfirmasi ke pengelola.'),
    ('Apa saja yang sudah termasuk?', 'Sewa mencakup kamar sesuai fasilitas yang tercantum. Tanyakan rincian listrik, air, parkir, dan layanan tambahan saat survei.'),
    ('Boleh membawa hewan peliharaan?', 'Aturan hewan peliharaan mengikuti kebijakan pengelola. Konfirmasikan jenis hewan dan kebutuhannya sebelum memutuskan sewa.'),
    ('Bagaimana cara survei kos?', 'Hubungi pengelola via WhatsApp untuk menanyakan kamar dan menyepakati waktu survei. Tidak ada booking otomatis di aplikasi.'),
  ];
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(vertical: 24),
        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.borderCard))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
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
        ]),
      );
}
