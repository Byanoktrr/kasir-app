import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:kasir/app/modules/home/controllers/dashboard_controller.dart';

class Barchart extends StatelessWidget {
  final DashboardController controller = Get.find();

  Barchart({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final data = controller.penjualanData;
      if (data.isEmpty) {
        return const Center(child: CircularProgressIndicator());
      }

      // Pastikan 'total_penjualan' adalah double
      final maxYValue = data
              .map((e) =>
                  double.tryParse(e['total_penjualan'].toString()) ?? 0.0)
              .reduce((a, b) => a > b ? a : b) *
          1.2;

      return Container(
        padding: const EdgeInsets.symmetric(
            vertical: 10, horizontal: 5), // Add padding to avoid title clipping
        child: BarChart(
          BarChartData(
            alignment: BarChartAlignment.spaceAround,
            maxY: maxYValue,
            titlesData: FlTitlesData(
              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 40, // Reserve space for left titles
                  getTitlesWidget: (value, meta) {
                    return Text(
                      value.toInt().toString(),
                      style: const TextStyle(fontSize: 10),
                    );
                  },
                ),
              ),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 30, // Reserve space for bottom titles
                  getTitlesWidget: (double value, TitleMeta meta) {
                    final int index = value.toInt();
                    if (index < 0 || index >= data.length)
                      return const SizedBox();
                    final label = data[index]['date']
                        .toString()
                        .substring(5); // Ambil MM-DD
                    return Padding(
                      padding: const EdgeInsets.only(top: 5),
                      child: Text(
                        label,
                        style: const TextStyle(fontSize: 10),
                      ),
                    );
                  },
                  interval: 1,
                ),
              ),
              topTitles:
                  const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              rightTitles:
                  const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            ),
            borderData: FlBorderData(show: false),
            barGroups: data.asMap().entries.map((entry) {
              int index = entry.key;
              var item = entry.value;
              return BarChartGroupData(
                x: index,
                barRods: [
                  BarChartRodData(
                    toY: double.tryParse(item['total_penjualan'].toString()) ??
                        0.0,
                    color: Colors.blue,
                    width: 14,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ],
              );
            }).toList(),
          ),
        ),
      );
    });
  }
}
