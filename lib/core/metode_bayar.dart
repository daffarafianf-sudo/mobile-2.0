/// Satu pilihan metode pembayaran yang ditampilkan di aplikasi.
class MetodeBayar {
  final String kode; // kode yang dikirim ke server
  final String label;
  final String ket;
  const MetodeBayar(this.kode, this.label, [this.ket = '']);
}

/// Checkout pembeli, sama dengan web: hanya bayar di toko.
const List<MetodeBayar> metodePembeli = [MetodeBayar('toko', 'Bayar di Toko')];

/// Kasir toko, sama dengan CARA_BAYAR_TOKO di web.
const List<Map<String, dynamic>> metodeKasir = [
  {'kode': 'tunai', 'label': 'CASH'},
  {'kode': 'qris', 'label': 'QRIS'},
  {'kode': 'transfer', 'label': 'BANK'},
];
