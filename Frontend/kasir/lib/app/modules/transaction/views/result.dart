import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:kasir/app/modules/product/controllers/product_controller.dart';
import 'package:kasir/app/modules/transaction/controllers/transaction_controller.dart';
import 'package:intl/intl.dart'; 

class Result extends StatelessWidget {
  Result({super.key});

  final productController = Get.find<ProductController>();
  final transactionController = Get.find<TransactionController>();

  @override
  Widget build(BuildContext context) {
    // Membuat instance NumberFormat untuk memformat harga
    final currencyFormat = NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0);

    final selectedProducts = productController.products
        .where(
            (p) => (transactionController.productQuantities[p['id']] ?? 0) > 0)
        .toList();

    final total = transactionController.getTotalSetelahPoin();
    final uangDiberi = transactionController.uangDiberi.value;
    final kembalian = uangDiberi - total;

    return Scaffold(
      appBar: AppBar(title: const Text('Hasil Transaksi')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Invoice',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: ListView.builder(
                itemCount: selectedProducts.length,
                itemBuilder: (_, index) {
                  final product = selectedProducts[index];
                  final qty =
                      transactionController.productQuantities[product['id']] ??
                          0;
                  final subtotal = transactionController.getSubtotal(product);

                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(product['name_product']),
                    subtitle: Text('Qty: $qty x ${currencyFormat.format(product['price'])}'),
                    trailing: Text('${currencyFormat.format(subtotal)}'),
                  );
                },
              ),
            ),
            const Divider(),
            Text('Total: ${currencyFormat.format(total)}'),
            Text('Uang Diberi: ${currencyFormat.format(uangDiberi)}'),
            Text('Kembalian: ${currencyFormat.format(kembalian)}'),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                ElevatedButton.icon(
                  onPressed: () async {
                    await transactionController.generateAndDownloadInvoice();
                  },
                  icon: const Icon(Icons.download),
                  label: const Text('Unduh'),
                ),
                ElevatedButton(
                  onPressed: () {
                    transactionController.productQuantities.clear();
                    transactionController.uangDiberi.value = 0;
                    Get.offAllNamed('/dashboard_kasir');
                  },
                  child: const Text('Selesai'),
                )
              ],
            )
          ],
        ),
      ),
    );
  }
}
