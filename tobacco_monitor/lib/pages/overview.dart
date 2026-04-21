import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart'; // 🔥 新增
import '../providers/data_provider.dart';
import 'detail.dart';
import 'login.dart'; // 🔥 新增

class OverviewDashboard extends StatelessWidget {
  const OverviewDashboard({super.key});

  @override
  Widget build(BuildContext context) {
    // 实时监听全局数据中心
    final dataProvider = context.watch<DataProvider>();
    final warehouseList = dataProvider.warehouseList;

    return Scaffold(
      appBar: AppBar(
        title: const Text('仓库状态总览面板', style: TextStyle(fontWeight: FontWeight.bold)),
        elevation: 1,
        backgroundColor: Colors.white,
        foregroundColor: Colors.black87,
        // 🔥 修改：actions 新增登出按钮
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Row(
              children: [
                Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    const Text('最后刷新', style: TextStyle(fontSize: 10, color: Colors.grey)),
                    Text(
                      dataProvider.lastRefreshTime.isEmpty ? "--:--:--" : dataProvider.lastRefreshTime,
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                const SizedBox(width: 16),
                // 🔥 新增：登出按钮
                IconButton(
                  icon: const Icon(Icons.logout, size: 20),
                  onPressed: () async {
                    SharedPreferences prefs = await SharedPreferences.getInstance();
                    prefs.setBool('isLoggedIn', false);
                    if (context.mounted) {
                      Navigator.pushReplacement(
                        context,
                        PageRouteBuilder(
                          pageBuilder: (context, animation, secondaryAnimation) => const LoginPage(),
                          transitionDuration: Duration.zero,
                          reverseTransitionDuration: Duration.zero,
                        ),
                      );
                    }
                  },
                ),
              ],
            ),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(24.0),
        child: GridView.builder(
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 4,
            crossAxisSpacing: 24,
            mainAxisSpacing: 24,
            childAspectRatio: 1.2,
          ),
          itemCount: warehouseList.length,
          itemBuilder: (context, index) {
            final warehouse = warehouseList[index];
            final bool isWarning = warehouse['isWarning'] ?? false;
            final Color cardColor = isWarning ? Colors.red.shade50 : Colors.white;
            final Color borderColor = isWarning ? Colors.red : Colors.transparent;

            return GestureDetector(
              onTap: () {
                Navigator.push(
                  context,
                  PageRouteBuilder(
                    pageBuilder: (context, animation, secondaryAnimation) =>
                        DetailMonitorPage(warehouseName: warehouse['name']),
                    transitionDuration: Duration.zero,
                    reverseTransitionDuration: Duration.zero,
                  ),
                );
              },
              child: OverviewCardWidget(
                cardColor: cardColor,
                borderColor: borderColor,
                warehouse: warehouse,
                isWarning: isWarning,
              ),
            );
          },
        ),
      ),
    );
  }
}

class OverviewCardWidget extends StatelessWidget {
  const OverviewCardWidget({
    super.key,
    required this.cardColor,
    required this.borderColor,
    required this.warehouse,
    required this.isWarning,
  });

  final Color cardColor;
  final Color borderColor;
  final Map<String, dynamic> warehouse;
  final bool isWarning;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: cardColor,
      elevation: 4,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: borderColor, width: 2),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  warehouse['name'] ?? '未知仓库',
                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                ),
                Icon(
                  isWarning ? Icons.warning_amber_rounded : Icons.check_circle,
                  color: isWarning ? Colors.red : Colors.green,
                  size: 32,
                )
              ],
            ),
            const Divider(),
            Text(
              '温度: ${warehouse['temperature'] ?? '--'} °C',
              style: const TextStyle(fontSize: 18),
            ),
            Text(
              '湿度: ${warehouse['humidity'] ?? '--'} %',
              style: const TextStyle(fontSize: 18),
            ),
          ],
        ),
      ),
    );
  }
}