import 'dart:convert';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:http/http.dart' as http;
import 'package:kasir/app/service/api_endpoint.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

class TransactionController extends GetxController {
  final box = GetStorage();

  var productQuantities = <int, int>{}.obs;
  var uangDiberi = 0.obs;
  var nomorTeleponMember = ''.obs;
  var memberId = 0;
  var isLoading = true.obs;
  var products = <Map<String, dynamic>>[].obs;
  var memberData = Rx<Map<String, dynamic>?>(null);
  var poinDigunakan = 0.obs;

  @override
  void onInit() {
    fetchProducts();
    super.onInit();
  }

  Future<void> fetchProducts() async {
    try {
      isLoading.value = true;
      final token = box.read('token');
      final response = await http.get(
        Uri.parse(ApiEndpoint.product),
        headers: {
          'Authorization': 'Bearer $token',
          'Accept': 'application/json',
        },
      );
      if (response.statusCode == 200) {
        final json = jsonDecode(response.body);
        final List data = json['data'];
        products.assignAll(List<Map<String, dynamic>>.from(data));
      } else {
        Get.snackbar(
            'Gagal', 'Gagal mengambil data produk: ${response.statusCode}');
      }
    } catch (e) {
      Get.snackbar('Error', 'Terjadi kesalahan: $e');
    } finally {
      isLoading.value = false;
    }
  }

  // Fetch Member Data
  Future<void> fetchMember() async {
    final phoneNumber = nomorTeleponMember.value;
    final token = box.read('token');
    try {
      final response = await http.post(
        Uri.parse('http://192.168.113.96:8000/api/members/find'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({'phone_number': phoneNumber}),
      );
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data != null && data['name'] != null) {
          memberData.value = data;
        } else {
          memberData.value = null;
        }
      } else {
        memberData.value = null;
      }
    } catch (e) {
      memberData.value = null;
    }
  }

  // Create New Member if needed
  Future<void> createNewMember({required String nama}) async {
    final box = GetStorage();
    final token = box.read('token');

    try {
      final url = Uri.parse('http://192.168.113.96:8000/api/members');

      final response = await http.post(
        url,
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'name': nama,
          'phone_number': nomorTeleponMember.value,
          'point': 0, // Poin bisa diatur sesuai kebutuhan
        }),
      );

      if (response.statusCode == 201 || response.statusCode == 200) {
        final newMember = jsonDecode(response.body);
        memberData.value = newMember; // Simpan data member yang baru dibuat
        print('🆕 Member baru berhasil dibuat: ${newMember['name']}');
      } else {
        Get.snackbar('Error', 'Gagal membuat member baru: ${response.body}');
      }
    } catch (e) {
      Get.snackbar('Error', 'Terjadi kesalahan: $e');
    }
  }

  // Process Payment for Member
  void increaseQty(int id) {
    productQuantities[id] = (productQuantities[id] ?? 0) + 1;
  }

  void decreaseQty(int id) {
    if ((productQuantities[id] ?? 0) > 0) {
      productQuantities[id] = productQuantities[id]! - 1;
    }
  }

  int getSubtotal(Map<String, dynamic> product) {
    int qty = productQuantities[product['id']] ?? 0;
    int price = int.tryParse(product['price'].toString()) ?? 0;
    return qty * price;
  }

  int getTotalSetelahPoin() {
    final total = getTotalBayar();
    final potongan = poinDigunakan.value * 1000;
    print("Potongan poin: $potongan, Total setelah poin: ${total - potongan}");
    return (total - potongan).clamp(0, total);
  }

  int getTotalBayar() {
    int total = 0;
    for (var product in products) {
      total += getSubtotal(product);
    }
    return total;
  }

  Future<void> bayarMember({
    required int userId,
    required List<int> productIds,
    required int pay,
    int totalQty = 0,
  }) async {
    final token = box.read('token');
    final totalSetelahPoin = getTotalSetelahPoin(); // <--- gunakan fungsi ini
    print('Total Harga: ${getTotalBayar()}');
    print('Total Harga Setelah Poin: $totalSetelahPoin');
    print('Poin Digunakan: ${poinDigunakan.value}');

    try {
      final url = Uri.parse(ApiEndpoint.payment);
      for (var productId in productIds) {
        int qty = productQuantities[productId] ?? 0;
        final response = await http.post(
          url,
          headers: {
            'Authorization': 'Bearer $token',
            'Accept': 'application/json',
            'Content-Type': 'application/json',
          },
          body: jsonEncode({
            "product_id": productId,
            "user_id": userId,
            "member_id": memberData.value?['id'],
            "total_price": totalSetelahPoin,
            "pay": pay,
            "change": pay - totalSetelahPoin,
            "qty": qty,
          }),
        );

        if (response.statusCode != 200 && response.statusCode != 201) {
          throw Exception("Gagal kirim transaksi untuk produk ID $productId");
        }

        totalQty += qty;
      }
      if (poinDigunakan.value == 0) {
        await tambahPoinMember(getTotalBayar());
      } else {
        await kurangiPoinMember(poinDigunakan.value);
      }

      await fetchProducts();
    } catch (e) {
      Get.snackbar("Error", "Gagal melakukan transaksi: $e");
      print("Error: $e");
    }
  }

  // Process Payment for Non-Member
  Future<void> bayarNonMember({
    required int userId,
    required List<int> productIds,
    required int total,
    required int pay,
  }) async {
    final token = box.read('token');
    try {
      final url = Uri.parse(ApiEndpoint.payment);

      for (var productId in productIds) {
        int qty = productQuantities[productId] ?? 0;

        final response = await http.post(
          url,
          headers: {
            'Authorization': 'Bearer $token',
            'Accept': 'application/json',
            'Content-Type': 'application/json',
          },
          body: jsonEncode({
            "product_id": productId,
            "user_id": userId,
            "member_id": null,
            "total_price": total,
            "pay": pay,
            "change": pay - total,
            "qty": qty, // kirim jumlah produk dibeli
          }),
        );

        if (response.statusCode != 200 && response.statusCode != 201) {
          throw Exception("Gagal kirim transaksi untuk produk ID $productId");
        }
      }

      await fetchProducts();
    } catch (e) {
      Get.snackbar("Error", "Gagal melakukan transaksi: $e");
    }
  }

  Future<void> kurangiPoinMember(int jumlah) async {
    final token = box.read('token');
    final member = memberData.value;

    if (member == null || jumlah <= 0) return;

    final memberId = member['id'];
    final currentPoint = member['point'] ?? 0;
    final updatedPoint = (currentPoint - jumlah).clamp(0, currentPoint);

    try {
      final url = Uri.parse('http://192.168.113.96:8000/api/members/$memberId');
      final response = await http.put(
        url,
        headers: {
          'Authorization': 'Bearer $token',
          'Accept': 'application/json',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'name': member['name'],
          'phone_number': member['phone_number'],
          'point': updatedPoint,
        }),
      );

      if (response.statusCode == 200) {
        final updatedData = jsonDecode(response.body);
        memberData.value = updatedData;
        print('❌ Poin member dikurangi: $jumlah');
      } else {
        Get.snackbar('Error', 'Gagal mengurangi poin: ${response.body}');
      }
    } catch (e) {
      Get.snackbar('Error', 'Terjadi kesalahan: $e');
    }
  }

  Future<void> tambahPoinMember(int totalHarga) async {
    final token = box.read('token');
    final member = memberData.value;

    // Pastikan member ada DAN total harga > 0 DAN poinDigunakan == 0
    if (member == null || totalHarga <= 0 || poinDigunakan.value > 0) return;

    final memberId = member['id'];
    final currentPoint = member['point'] ?? 0;

    // Hitung poin baru = 1% dari total harga
    final poinBaru = (totalHarga * 0.01).floor();

    if (poinBaru > 0) {
      try {
        final url = Uri.parse('${ApiEndpoint.member}/$memberId');
        final response = await http.put(
          url,
          headers: {
            'Authorization': 'Bearer $token',
            'Accept': 'application/json',
            'Content-Type': 'application/json',
          },
          body: jsonEncode({
            'name': member['name'],
            'phone_number': member['phone_number'],
            'point': currentPoint + poinBaru,
          }),
        );

        if (response.statusCode == 200) {
          final updatedData = jsonDecode(response.body);
          memberData.value = updatedData;
          print('✅ Poin member ditambahkan: $poinBaru');
        } else {
          print('Gagal menambah poin: ${response.body}');
        }
      } catch (e) {
        print('Error tambah poin: $e');
      }
    }
  }

  Future<void> generateAndDownloadInvoice() async {
    final pdf = pw.Document();

    final selectedProducts = products
        .where((p) => (productQuantities[p['id']] ?? 0) > 0)
        .map((p) => {
              ...p,
              'qty': productQuantities[p['id']]!,
            })
        .toList();

    final total = getTotalBayar();
    final uang = uangDiberi.value;
    final kembalian = uang - total;

    pdf.addPage(
      pw.Page(
        build: (pw.Context context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text('Invoice',
                  style: pw.TextStyle(
                      fontSize: 24, fontWeight: pw.FontWeight.bold)),
              pw.SizedBox(height: 16),
              ...selectedProducts.map((product) {
                final qty = product['qty'];
                final price = int.parse(product['price'].toString());
                final subtotal = qty * price;
                return pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text('${product['name_product']}'),
                    pw.Text('Qty: $qty x Rp $price = Rp $subtotal'),
                    pw.SizedBox(height: 8),
                  ],
                );
              }),
              pw.Divider(),
              pw.Text('Total: Rp $total'),
              pw.Text('Uang Diberi: Rp $uang'),
              pw.Text('Kembalian: Rp $kembalian'),
            ],
          );
        },
      ),
    );

    await Printing.layoutPdf(
      onLayout: (PdfPageFormat format) async => pdf.save(),
    );
  }
}
