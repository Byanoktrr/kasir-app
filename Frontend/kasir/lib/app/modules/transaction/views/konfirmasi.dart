import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:kasir/app/modules/transaction/controllers/transaction_controller.dart';

class Konfirmasi extends StatelessWidget {
  const Konfirmasi({super.key});

  @override
  Widget build(BuildContext context) {
    final transactionController = Get.find<TransactionController>();
    final TextEditingController namaController = TextEditingController();

    return Scaffold(
      appBar: AppBar(title: const Text('Konfirmasi Transaksi')),
      body: Obx(() {
        if (transactionController.isLoading.value) {
          return const Center(child: CircularProgressIndicator());
        }

        final total = transactionController.getTotalBayar();
        final totalSetelahPoin = transactionController.getTotalSetelahPoin();
        final bayar = transactionController.uangDiberi.value;
        final kembalian = bayar - totalSetelahPoin;

        return Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              transactionController.memberData.value != null
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                            'Nama Member: ${transactionController.memberData.value!['name']}'),
                        Text(
                            'Poin Tersisa: ${transactionController.memberData.value!['point']}'),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            const Text('Gunakan Poin: '),
                            Expanded(
                              child: TextField(
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(
                                  hintText: 'Jumlah poin',
                                  border: OutlineInputBorder(),
                                ),
                                onChanged: (value) {
                                  int poin = int.tryParse(value) ?? 0;
                                  final maxPoin = transactionController
                                          .memberData.value!['point'] ??
                                      0;
                                  // Batas maksimal poin yang bisa digunakan
                                  transactionController.poinDigunakan.value =
                                      poin.clamp(0, maxPoin).toInt();
                                },
                              ),
                            ),
                          ],
                        ),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Member tidak ditemukan'),
                        const SizedBox(height: 8),
                        TextField(
                          controller: namaController,
                          decoration: const InputDecoration(
                            labelText: 'Nama Member Baru',
                            border: OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 8),
                        ElevatedButton(
                          onPressed: () async {
                            final namaMember = namaController.text.trim();
                            if (namaMember.isNotEmpty) {
                              await transactionController.createNewMember(
                                  nama: namaMember);
                              await transactionController.fetchMember();
                            } else {
                              Get.snackbar('Error', 'Nama member harus diisi');
                            }
                          },
                          child: const Text('Buat Member Baru'),
                        ),
                      ],
                    ),
              const SizedBox(height: 16),
              // Memanggil fungsi getTotalSetelahPoin() dan menampilkan nilai yang dikembalikan
              Text('Total Harga: Rp $total'),
              Text('Potongan Poin: Rp ${total - totalSetelahPoin}'),
              Text('Total Dibayar: Rp $totalSetelahPoin'),
              Text('Uang Diberi: Rp $bayar'),
              Text('Kembalian: Rp $kembalian'),
              const Spacer(),
              ElevatedButton(
                onPressed: () async {
                  final box = GetStorage();
                  final userId = box.read('user_id');

                  if (userId == null || userId is! int) {
                    Get.snackbar(
                        'Error', 'User belum login atau ID tidak valid');
                    return;
                  }

                  final productIds = transactionController
                      .productQuantities.entries
                      .where((entry) => entry.value > 0)
                      .map((entry) => entry.key)
                      .toList();
                  if (transactionController.poinDigunakan.value == 0) {
                    // Poin tidak digunakan, tambahkan poin berdasarkan totalQty (jumlah barang yang dibeli)
                    final totalQty = transactionController
                        .productQuantities.values
                        .fold(0, (sum, qty) => sum + qty);
                    await transactionController.tambahPoinMember(totalQty);
                  }
                  await transactionController.bayarMember(
                    userId: userId,
                    productIds: productIds,
                    pay: bayar,
                  );

                  Get.toNamed('/result');
                },
                child: const Text('Selesaikan Transaksi'),
              ),
            ],
          ),
        );
      }),
    );
  }
}
