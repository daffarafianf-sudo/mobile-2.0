
import 'package:flutter/material.dart';

import '../../core/api.dart';
import '../../core/pantau_pesanan.dart';
import '../../core/ui.dart';
import 'pembeli_frame.dart';
import 'pembeli_ui.dart';
import '../../core/aset.dart';

// ═════════════════════════ Daftar pesanan ═════════════════════════

/// "PESANAN" dengan pil Berjalan / Riwayat (`pembeli/pesanan/index` & `riwayat`).
class PesananListPage extends StatefulWidget {
  final bool riwayat;
  const PesananListPage({super.key, this.riwayat = false});

  @override
  State<PesananListPage> createState() => _PesananListPageState();
}

class _PesananListPageState extends State<PesananListPage> {
  late bool _riwayat = widget.riwayat;
  final ScrollController _sc = ScrollController();
  int _page = 1;
  bool _loading = true;
  String _error = '';
  Map<String, dynamic>? _data; // paginator

  @override
  void initState() {
    super.initState();
    PantauPesanan.belumDilihat.value = 0;
    _muat();
  }

  @override
  void dispose() {
    _sc.dispose();
    super.dispose();
  }

  Future<void> _muat() async {
    setState(() {
      _loading = true;
      _error = '';
    });
    try {
      final r = await Api.get(
          _riwayat ? '/pembeli/pesanan/riwayat' : '/pembeli/pesanan',
          query: {'page': _page > 1 ? _page : null},
          cache: true);
      if (!mounted) return;
      setState(() {
        _data = mapOf(r['pesanan']);
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = '$e';
        _loading = false;
      });
    }
  }

  void _ganti(bool riwayat) {
    if (riwayat == _riwayat) return;
    _riwayat = riwayat;
    _page = 1;
    _data = null;
    _muat();
  }

  void _keHalaman(int p) {
    _page = p;
    _muat();
    if (_sc.hasClients) _sc.jumpTo(0);
  }

  Future<void> _buka(int id) async {
    await pergi(context, PesananDetailPage(id: id, dariDaftar: true));
    if (mounted) _muat(); // web memuat ulang saat kembali
  }

  @override
  Widget build(BuildContext context) {
    return PembeliFrame(
      child: WPage(controller: _sc, onRefresh: _muat, children: [
        const WTitle('PESANAN'),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 4, 4, 16),
          child: Row(children: [
            WPill('Berjalan', on: !_riwayat, onTap: () => _ganti(false)),
            const SizedBox(width: 14),
            WPill('Riwayat', on: _riwayat, onTap: () => _ganti(true)),
          ]),
        ),
        _isi(),
      ]),
    );
  }

  Widget _isi() {
    if (_loading && _data == null) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 60),
        child: Center(child: CircularProgressIndicator(color: W.pink600)),
      );
    }
    final d = _data;
    if (d == null) {
      return WEmpty(
          emoji: '⚠️',
          judul: 'Gagal memuat pesanan',
          teks: _error,
          tombol: 'Coba lagi',
          onTap: _muat);
    }
    final data = listOf(d['data']);
    if (data.isEmpty) {
      return WEmpty(
        emoji: '📦',
        judul: _riwayat
            ? 'Belum ada riwayat pesanan.'
            : 'Tidak ada pesanan yang sedang berjalan.',
        teks: '',
        tombol: 'Belanja Sekarang',
        onTap: () => bukaKatalog(context),
      );
    }
    return Opacity(
      opacity: _loading ? 0.5 : 1,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (var i = 0; i < data.length; i++) ...[
          if (i > 0) const SizedBox(height: 12),
          _kartu(data[i]),
        ],
        WPager(
          page: toInt(d['current_page']),
          last: toInt(d['last_page']),
          onPage: _keHalaman,
        ),
      ]),
    );
  }

  Widget _kartu(Map<String, dynamic> p) {
    final status = str(p['status']);
    return GestureDetector(
      onTap: () => _buka(toInt(p['id'])),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: W.pink,
          borderRadius: BorderRadius.circular(18),
          boxShadow: W.shadowSm,
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(str(p['kode_pesanan']),
                    style: W.t(13, w: FontWeight.w700, h: 1.3)),
              ),
              const SizedBox(width: 8),
              WStatus(str(p['label_status'], status), nadaStatus(status)),
            ],
          ),
          const SizedBox(height: 2),
          Text(tglw(p['tanggal']), style: W.t(11, color: W.teks3)),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(rpw(p['total_harga']), style: W.t(13, w: FontWeight.w700)),
              Text(str(p['label_pembayaran']), style: W.t(11, color: W.teks3)),
            ],
          ),
        ]),
      ),
    );
  }
}

// ═════════════════════════ Detail pesanan ═════════════════════════

class PesananDetailPage extends StatefulWidget {
  final int id;

  /// true = halaman ini dibuka dari daftar pesanan, jadi "Kembali" cukup menutup halaman.
  final bool dariDaftar;

  const PesananDetailPage(
      {super.key, required this.id, this.dariDaftar = false});

  @override
  State<PesananDetailPage> createState() => _PesananDetailPageState();
}

class _PesananDetailPageState extends State<PesananDetailPage> {
  Map<String, dynamic>? _p;
  bool _loading = true;
  bool _sibuk = false;
  String _error = '';

  @override
  void initState() {
    super.initState();
    _muat();
  }

  Future<void> _muat() async {
    try {
      final r = await Api.get('/pembeli/pesanan/${widget.id}');
      if (!mounted) return;
      setState(() {
        _p = mapOf(r['pesanan']);
        _loading = false;
        _error = '';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = '$e';
      });
    }
  }

  Future<void> _batal() async {
    final ya = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        content: Text('Batalkan pesanan ini?', style: W.t(14)),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: Text('Batal', style: W.t(13, color: W.muted))),
          TextButton(
              onPressed: () => Navigator.pop(c, true),
              child: Text('OK', style: W.t(13, w: FontWeight.w600, color: W.pink600))),
        ],
      ),
    );
    if (ya != true || _sibuk) return;
    setState(() => _sibuk = true);
    try {
      final r = await Api.post('/pembeli/pesanan/${widget.id}/batal');
      toast(str(r['message']));
      await _muat();
    } catch (e) {
      toast('$e');
    } finally {
      if (mounted) setState(() => _sibuk = false);
    }
  }

  void _kembali() {
    final nav = Navigator.of(context);
    if (widget.dariDaftar && nav.canPop()) {
      nav.pop();
      return;
    }
    final selesai = ['selesai', 'dibatalkan'].contains(str(_p?['status']));
    nav.pushReplacement(MaterialPageRoute(
        builder: (_) => PesananListPage(riwayat: selesai)));
  }

  // ───────── tampilan ─────────

  @override
  Widget build(BuildContext context) {
    return PembeliFrame(
      child: WPage(onRefresh: _muat, children: [
        const WTitle('PESANAN'),
        _isi(),
      ]),
    );
  }

  Widget _isi() {
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 60),
        child: Center(child: CircularProgressIndicator(color: W.pink600)),
      );
    }
    final p = _p;
    if (p == null) {
      return WEmpty(
          emoji: '⚠️',
          judul: 'Gagal memuat pesanan',
          teks: _error,
          tombol: 'Coba lagi',
          onTap: () {
            setState(() => _loading = true);
            _muat();
          });
    }

    final status = str(p['status']);
    final items = listOf(p['item']);
    final bayar = p['pembayaran'] is Map ? mapOf(p['pembayaran']) : null;
    final potongan = toInt(p['potongan']);

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      // ── kepala pesanan ──
      WKotak(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(str(p['kode_pesanan']), style: W.t(14, w: FontWeight.w700)),
                  Text(tglw(p['tanggal']), style: W.t(11.5, color: W.muted)),
                ]),
              ),
              const SizedBox(width: 8),
              WStatus(str(p['label_status'], status), nadaStatus(status)),
            ],
          ),
          if (status == 'dibatalkan' && str(p['alasan_batal']).isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text('Alasan pembatalan: ${str(p['alasan_batal'])}',
                  style: W.t(12.5, color: W.danger)),
            ),
        ]),
      ),
      const SizedBox(height: 12),

      // ── barang ──
      for (final it in items) ...[
        _item(it),
        const SizedBox(height: 12),
      ],

      // ── pembayaran ──
      if (bayar != null) ...[
        _pembayaran(p, bayar),
        const SizedBox(height: 16),
      ],

      // ── ringkasan ──
      WKotak(
        title: 'Ringkasan',
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (potongan > 0) ...[
            WRow('Subtotal', rpw(p['subtotal'])),
            WRow('Promo ${str(p['promo'])}', '− ${rpw(potongan)}', warna: W.ok),
          ],
          WTotal('Total', rpw(p['total_harga'])),
          const SizedBox(height: 14),
          WBtn('Kembali', kind: WBtnKind.ghost, block: true, onTap: _kembali),
          if (status == 'menunggu_pembayaran') ...[
            const SizedBox(height: 8),
            WBtn('Batalkan Pesanan',
                kind: WBtnKind.danger, block: true, onTap: _sibuk ? null : _batal),
          ],
        ]),
      ),
    ]);
  }

  Widget _item(Map<String, dynamic> it) {
    final pid = toInt(it['produk_id']);
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: W.pink,
        borderRadius: BorderRadius.circular(18),
        boxShadow: W.shadowSm,
      ),
      child: IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          GestureDetector(
            onTap: pid > 0 ? () => bukaProduk(context, pid) : null,
            child: Container(
              width: 86,
              height: 86,
              decoration: kThumbDeco.copyWith(borderRadius: BorderRadius.circular(12)),
              clipBehavior: Clip.antiAlias,
              child: WImg(it['foto_url'] == null ? null : '${it['foto_url']}'),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(str(it['produk']), style: W.t(13, w: FontWeight.w600, h: 1.3)),
              const SizedBox(height: 2),
              Text('${str(it['warna'])} · ${str(it['ukuran'])}',
                  style: W.t(11, color: W.teks3)),
              const Spacer(),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('${toInt(it['jumlah'])} × ${rpw(it['harga'])}',
                      style: W.t(11, color: W.teks3)),
                  Text(rpw(it['subtotal']), style: W.t(13, w: FontWeight.w700)),
                ],
              ),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _baris(String kiri, Widget kanan) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Text(kiri, style: W.t(13)),
            const SizedBox(width: 12),
            Flexible(child: kanan),
          ],
        ),
      );

  Widget _tebal(String t) =>
      Text(t, textAlign: TextAlign.right, style: W.t(13, w: FontWeight.w700));

  Widget _pembayaran(Map<String, dynamic> p, Map<String, dynamic> bayar) {
    final status = str(p['status']);
    final sp = str(bayar['status']);

    final isi = <Widget>[
      _baris('Metode', _tebal(str(bayar['label_metode']))),
      _baris('Status',
          Align(
              alignment: Alignment.centerRight,
              child: WStatus(str(bayar['label_status'], sp), nadaStatus(sp)))),
      if (status == 'menunggu_pembayaran')
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: WAlert(
            child: Text('Bayar ${rpw(p['total_harga'])} langsung di toko.'),
          ),
        ),
    ];

    return WKotak(
      title: 'Pembayaran',
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: isi),
    );
  }
}
