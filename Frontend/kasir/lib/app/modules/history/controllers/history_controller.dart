import 'dart:convert';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:http/http.dart' as http;
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'dart:io';
import 'package:excel/excel.dart';
import 'package:path_provider/path_provider.dart';
import 'package:intl/intl.dart';
import 'package:flutter/material.dart';
import 'package:open_file/open_file.dart';

class HistoryController extends GetxController {
  final box = GetStorage();
  var groupedPayments = [].obs;
  var isLoading = true.obs;

  @override
  void onInit() {
    fetchPayments();
    super.onInit();
  }

  Future<void> fetchPayments() async {
    final token = box.read('token');
    try {
      isLoading.value = true;
      final response = await http.get(
        Uri.parse('http://192.168.113.96:8000/api/payments'),
        headers: {
          'Authorization': 'Bearer $token',
          'Accept': 'application/json',
        },
      );

      if (response.statusCode == 200) {
        final List data = jsonDecode(response.body)['data'];
        groupedPayments.value = data;
      } else {
        Get.snackbar('Error', 'Gagal mengambil riwayat transaksi');
      }
    } catch (e) {
      Get.snackbar('Error', 'Terjadi kesalahan: $e');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> generatePDF(Map group) async {
    final pdf = pw.Document();

    final items = group['items'] as List;

    pdf.addPage(
      pw.Page(
        margin: pw.EdgeInsets.all(20),
        build: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.center,
          children: [
            pw.Text(
              'Kasir Mantap',
              style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 8),
            pw.Text(
              'Minimarket Kasir Mantap',
              style: pw.TextStyle(fontSize: 14),
            ),
            pw.Text(
              'Jl. Contoh No. 123',
              style: pw.TextStyle(fontSize: 12),
            ),
            pw.SizedBox(height: 16),
            pw.Divider(),
            pw.Align(
              alignment: pw.Alignment.centerLeft,
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text('Tanggal: ${group['created_at']}',
                      style: pw.TextStyle(fontSize: 12)),
                  pw.SizedBox(height: 8),
                  pw.Text('Produk:',
                      style: pw.TextStyle(
                          fontSize: 14, fontWeight: pw.FontWeight.bold)),
                  pw.Table(
                    border: null,
                    columnWidths: {
                      0: pw.FlexColumnWidth(3), // Product name
                      1: pw.FlexColumnWidth(1), // Qty
                      2: pw.FlexColumnWidth(2), // Price
                    },
                    children: items.map((p) {
                      final product = p['product'];
                      final productName = product != null
                          ? product['name_product']
                          : '[Produk tidak ditemukan]';
                      final qty = p['qty'] ?? 0;
                      final price = product != null ? product['price'] ?? 0 : 0;
                      return pw.TableRow(
                        children: [
                          pw.Padding(
                            padding: pw.EdgeInsets.symmetric(vertical: 2),
                            child: pw.Text(productName,
                                style: pw.TextStyle(fontSize: 12)),
                          ),
                          pw.Padding(
                            padding: pw.EdgeInsets.symmetric(vertical: 2),
                            child: pw.Text('x$qty',
                                style: pw.TextStyle(fontSize: 12)),
                          ),
                          pw.Padding(
                            padding: pw.EdgeInsets.symmetric(vertical: 2),
                            child: pw.Text(
                              'Rp $price',
                              style: pw.TextStyle(fontSize: 12),
                              textAlign:
                                  pw.TextAlign.right, // Align price to right
                            ),
                          ),
                        ],
                      );
                    }).toList(),
                  ),
                  pw.SizedBox(height: 16),
                  pw.Divider(),
                  pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Text('Total:', style: pw.TextStyle(fontSize: 12)),
                      pw.Text('Rp ${group['total_price']}',
                          style: pw.TextStyle(fontSize: 12)),
                    ],
                  ),
                  pw.SizedBox(height: 4),
                  pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Text('Bayar:', style: pw.TextStyle(fontSize: 12)),
                      pw.Text('Rp ${group['pay']}',
                          style: pw.TextStyle(fontSize: 12)),
                    ],
                  ),
                  pw.SizedBox(height: 4),
                  pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Text('Kembali:', style: pw.TextStyle(fontSize: 12)),
                      pw.Text('Rp ${group['change']}',
                          style: pw.TextStyle(fontSize: 12)),
                    ],
                  ),
                ],
              ),
            ),
            pw.SizedBox(height: 16),
            pw.Divider(),
            pw.SizedBox(height: 8),
            pw.Text(
              'Terima Kasih Telah Berbelanja!',
              style: pw.TextStyle(fontSize: 12),
            ),
            pw.Text(
              'Kasir Mantap - Pelayanan Terbaik',
              style: pw.TextStyle(fontSize: 10),
            ),
          ],
        ),
      ),
    );

    await Printing.layoutPdf(onLayout: (format) async => pdf.save());
  }

  Future<void> generateExcel() async {
    final excel = Excel.createExcel();
    final Sheet sheet = excel['Sheet1'];

    // Tambahkan judul
    final titleCell =
        sheet.cell(CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 0));
    titleCell.value = TextCellValue('DATA PENJUALAN KASIR');
    titleCell.cellStyle = CellStyle(
      bold: true,
      fontSize: 16,
      horizontalAlign: HorizontalAlign.Center,
    );
    sheet.merge(
      CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 0),
      CellIndex.indexByColumnRow(columnIndex: 5, rowIndex: 0),
      customValue: TextCellValue('DATA PENJUALAN KASIR'),
    );

    // Header
    final headers = [
      'Tanggal',
      'Total',
      'Bayar',
      'Kembali',
      'Produk',
      'Member'
    ];
    for (var i = 0; i < headers.length; i++) {
      final cell =
          sheet.cell(CellIndex.indexByColumnRow(columnIndex: i, rowIndex: 1));
      cell.value = TextCellValue(headers[i]);
      cell.cellStyle =
          CellStyle(bold: true, horizontalAlign: HorizontalAlign.Center);
    }

    // Data Rows
    for (int i = 0; i < groupedPayments.length; i++) {
      final group = groupedPayments[i];
      final date = group['created_at']?.toString() ?? '-';
      final total = double.tryParse(group['total_price'].toString()) ?? 0;
      final pay = double.tryParse(group['pay'].toString()) ?? 0;
      final change = double.tryParse(group['change'].toString()) ?? 0;

      final products = group['items'];
      final productList = products.map((p) {
        final product = p['product'];
        final name = product != null
            ? product['name_product']
            : '[Produk tidak ditemukan]';
        final qty = p['qty'];
        return '$name x$qty';
      }).join(', ');

      final member = group['member'] != null &&
              group['member'] is Map &&
              group['member']['name'] != null &&
              group['member']['name'].toString().isNotEmpty
          ? group['member']['name'].toString()
          : 'Non-Member';

      final rowIndex = i + 2;
      sheet
          .cell(CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: rowIndex))
          .value = TextCellValue(date);
      sheet
          .cell(CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: rowIndex))
          .value = DoubleCellValue(total);
      sheet
          .cell(CellIndex.indexByColumnRow(columnIndex: 2, rowIndex: rowIndex))
          .value = DoubleCellValue(pay);
      sheet
          .cell(CellIndex.indexByColumnRow(columnIndex: 3, rowIndex: rowIndex))
          .value = DoubleCellValue(change);
      sheet
          .cell(CellIndex.indexByColumnRow(columnIndex: 4, rowIndex: rowIndex))
          .value = TextCellValue(productList);
      sheet
          .cell(CellIndex.indexByColumnRow(columnIndex: 5, rowIndex: rowIndex))
          .value = TextCellValue(member);
    }

    // Atur lebar kolom
    for (var i = 0; i < headers.length; i++) {
      sheet.setColumnWidth(i, 25);
    }

    try {
      final dir = await getTemporaryDirectory();
      final timestamp = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
      final path = "${dir.path}/riwayat_transaksi_$timestamp.xlsx";

      final fileBytes = excel.encode();
      final file = File(path)
        ..createSync(recursive: true)
        ..writeAsBytesSync(fileBytes!);

      Get.snackbar(
        'Berhasil',
        'File disimpan di $path',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Colors.green,
        colorText: Colors.white,
        duration: const Duration(seconds: 4),
        mainButton: TextButton(
          onPressed: () {
            OpenFile.open(path);
          },
          child: const Text(
            'Buka File',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
          ),
        ),
      );
    } catch (e) {
      Get.snackbar(
        'Gagal',
        'Terjadi kesalahan saat menyimpan file: ${e.toString()}',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
    }
  }
}

// try {
//       final dir = await getApplicationDocumentsDirectory();
//       final path = "${dir.path}/riwayat_transaksi.xlsx";

//       final fileBytes = excel.encode();
//       final file = File(path)
//         ..createSync(recursive: true)
//         ..writeAsBytesSync(fileBytes!);

//       Get.snackbar('Berhasil', 'File disimpan di:\n$path');
//     } catch (e) {
//       Get.snackbar('Gagal', 'Gagal menyimpan file: $e');
//     }
//   }
