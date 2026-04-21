//import 'dart:math';
import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:video_player/video_player.dart';
import 'package:provider/provider.dart';
import '../providers/data_provider.dart';
import 'history.dart';
import 'package:dio/dio.dart';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:file_picker/file_picker.dart';

class DetailMonitorPage extends StatefulWidget {
  final String warehouseName;
  const DetailMonitorPage({super.key, required this.warehouseName});

  @override
  State<DetailMonitorPage> createState() => _DetailMonitorPageState();
}

class _DetailMonitorPageState extends State<DetailMonitorPage> {
  VideoPlayerController? _videoController;
  bool _isDisposed = false;
  bool _hasVideoError = false;

  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 300), () {
      if (!_isDisposed && mounted) {
        _initVideoPlayer();
      }
    });
  }

  // 优化后的视频初始化方法
  Future<void> _initVideoPlayer() async {
    // 1. 彻底释放旧的 Controller
    if (_videoController != null) {
      final oldController = _videoController!;
      _videoController = null; // 先置空，防止 UI 在销毁期间访问
      await oldController.pause();
      await oldController.dispose();
    }

    if (_isDisposed || !mounted) return;

    setState(() {
      _hasVideoError = false;
    });

    try {
      _videoController = VideoPlayerController.networkUrl(
          Uri.parse('http://127.0.0.1:5000/static/mock_camera.mp4')
      );
      
      await _videoController!.initialize();
      
      if (!_isDisposed && mounted) {
        setState(() {
          _hasVideoError = false;
        });
        _videoController?.setLooping(true);
        _videoController?.setVolume(0.0);
        _videoController?.play();
      }
    } catch (e) {
      debugPrint('视频加载失败: $e'); 
      if (!_isDisposed && mounted) {
        setState(() {
          _hasVideoError = true;
        });
      }
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    // 彻底销毁
    final controller = _videoController;
    _videoController = null;
    controller?.dispose();
    super.dispose();
  }

  // 🔥 最终稳定版：选择路径 + 导出CSV（Windows 100%可用）
  Future<void> _exportData(BuildContext context) async {
    final Dio dio = Dio();
    final String warehouse = widget.warehouseName;

    try {
      // 加载提示
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("准备导出，请选择保存文件夹...")),
      );

      // 1. 选择文件夹
      String? saveDir = await FilePicker.platform.getDirectoryPath();

      if (saveDir == null || saveDir.isEmpty) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("已取消导出")),
        );
        return;
      }

      // 2. 生成安全文件名（Windows 不允许特殊字符）
      String timeKey = DateTime.now()
          .toIso8601String()
          .replaceAll(RegExp(r'[^0-9]'), '');
      String fileName = "${warehouse}_历史数据_$timeKey.csv";

      // 3. 拼接正确路径（Windows 专用）
      String savePath = '$saveDir\\$fileName';

      // 4. 开始下载
      await dio.download(
        'http://127.0.0.1:5000/api/export/$warehouse',
        savePath,
      );

      // 5. 成功提示
      if (mounted) {
        showDialog(
          context: context,
          builder: (c) => AlertDialog(
            title: const Text("✅ 导出成功"),
            content: Text("文件已保存至：\n\n$savePath"),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(c),
                child: const Text("确定"),
              ),
            ],
          ),
        );
      }
    } catch (e) {
      // 错误提示
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("❌ 导出失败：$e")),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final dataProvider = context.watch<DataProvider>();
    final currentData = dataProvider.getWarehouse(widget.warehouseName);
    final tempHistoryList = dataProvider.tempHistory[widget.warehouseName] ?? [];
    final humHistoryList = dataProvider.humHistory[widget.warehouseName] ?? [];
    final historySpots = dataProvider.getTempFlSpots(widget.warehouseName);
    final humiditySpots = dataProvider.getHumFlSpots(widget.warehouseName);

    final bool isWarning = currentData['isWarning'] ?? false;
    final Color overallColor = isWarning ? Colors.red : Colors.green;

    String statusText = '安全';
    if (isWarning) {
      List<String> errorTypes = [];
      if (currentData['temperature'] > 30.0) errorTypes.add('温度');
      if (currentData['humidity'] > 70.0) errorTypes.add('湿度');
      if (currentData['hasPest'] == true) errorTypes.add('病虫害');
      statusText = '${errorTypes.join('、')}报警！';
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF0F2F5),
      appBar: AppBar(
        title: Text('${widget.warehouseName} - 实时环境监控中枢', style: const TextStyle(fontWeight: FontWeight.bold)),
        elevation: 0,
        backgroundColor: Colors.white,
        foregroundColor: Colors.black87,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, size: 20),
            onPressed: () {
              dataProvider.refreshData();
              _initVideoPlayer();
            },
          ),
          // 🔥 新增：查看历史数据
          IconButton(
            icon: const Icon(Icons.history, size: 20),
            onPressed: () {
              Navigator.push(
                context,
                PageRouteBuilder(
                  pageBuilder: (context, animation, secondaryAnimation) =>
                      HistoryPage(warehouseName: widget.warehouseName),
                  transitionDuration: Duration.zero,
                  reverseTransitionDuration: Duration.zero,
                ),
              );
            },
          ),
          // 🔥 新增：导出数据
          IconButton(
            icon: const Icon(Icons.download, size: 20),
            onPressed: () => _exportData(context),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 6,
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    VideoWidget(
                      videoController: _videoController,
                      hasVideoError: _hasVideoError,
                      onRetry: _initVideoPlayer,
                      onPlayPause: () {
                        setState(() {
                          if (_videoController?.value.isPlaying ?? false) {
                            _videoController?.pause();
                          } else {
                            _videoController?.play();
                          }
                        });
                      },
                      isPlaying: _videoController?.value.isPlaying ?? false,
                    ),
                    const SizedBox(height: 20),
                    FourCardsWidget(currentData: currentData, isWarning: isWarning, statusText: statusText, overallColor: overallColor)
                  ],
                ),
              ),
            ),
            const SizedBox(width: 24),
            Expanded(
              flex: 4,
              child: Column(
                children: [
                  // 调用 LineChartWidget
                  LineChartWidget(
                    historySpots: historySpots,
                    currentData: currentData,
                    humiditySpots: humiditySpots,
                    tempHistoryList: tempHistoryList,
                    humHistoryList: humHistoryList,
                    warehouseName: widget.warehouseName,
                    dataProvider: dataProvider,
                  ),
                  const SizedBox(height: 20),
                  LogWidget(dataProvider: dataProvider, warehouseName: widget.warehouseName)
                ],
              ),
            )
          ],
        ),
      ),
    );
  }
}

class FourCardsWidget extends StatelessWidget {
  const FourCardsWidget({
    super.key,
    required this.currentData,
    required this.isWarning,
    required this.statusText,
    required this.overallColor,
  });

  final Map<String, dynamic> currentData;
  final bool isWarning;
  final String statusText;
  final Color overallColor;

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        children: [
          Expanded(
            child: _SensorCard(
                icon: Icons.thermostat,
                title: '当前温度',
                value: '${currentData['temperature']}°C',
                color: (currentData['temperature'] > 30.0) ? Colors.red : Colors.orange
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: _SensorCard(
                icon: Icons.water_drop,
                title: '当前湿度',
                value: '${currentData['humidity']}%',
                color: (currentData['humidity'] > 70.0) ? Colors.red : Colors.blue
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: _SensorCard(
                icon: Icons.bug_report,
                title: '病虫害监测',
                value: (currentData['hasPest'] == true) ? '发现异常' : '安全',
                color: (currentData['hasPest'] == true) ? Colors.red : Colors.green
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: _SensorCard(
                icon: isWarning ? Icons.warning_amber_rounded : Icons.check_circle_outline,
                title: '综合状态',
                value: statusText,
                color: overallColor
            ),
          ),
        ],
      ),
    );
  }
}

class VideoWidget extends StatelessWidget {
  const VideoWidget({
    super.key,
    required this.videoController,
    required this.hasVideoError,
    required this.onRetry,
    required this.onPlayPause,
    required this.isPlaying,
  });

  final VideoPlayerController? videoController;
  final bool hasVideoError;
  final VoidCallback onRetry;
  final VoidCallback onPlayPause;
  final bool isPlaying;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 4,
      shadowColor: Colors.black12,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Container(
        height: 420,
        width: double.infinity,
        decoration: BoxDecoration(color: Colors.black, borderRadius: BorderRadius.circular(16)),
        clipBehavior: Clip.hardEdge,
        child: Stack(
          children: [
            if (videoController?.value.isInitialized ?? false)
              SizedBox.expand(
                child: FittedBox(
                  fit: BoxFit.cover,
                  child: SizedBox(
                    width: videoController?.value.size.width ?? 0,
                    height: videoController?.value.size.height ?? 0,
                    child: VideoPlayer(videoController!),
                  ),
                ),
              )
            else if (hasVideoError)
              Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    const Icon(Icons.video_camera_back_outlined, color: Colors.grey, size: 64),
                    const SizedBox(height: 16),
                    const Text('视频流加载失败', style: TextStyle(color: Colors.white, fontSize: 18)),
                    const SizedBox(height: 24),
                    ElevatedButton(
                      onPressed: onRetry,
                      child: const Text('重试连接'),
                    ),
                  ],
                ),
              )
            else
              const Center(child: CircularProgressIndicator(color: Colors.blue, strokeWidth: 2)),

            Positioned(
              top: 16,
              left: 16,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(color: Colors.red.withOpacity(0.8), borderRadius: BorderRadius.circular(4)),
                child: const Row(
                  children: [
                    Icon(Icons.fiber_manual_record, color: Colors.white, size: 12),
                    SizedBox(width: 4),
                    Text('LIVE', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12)),
                  ],
                ),
              ),
            ),
            Positioned(
              bottom: 16,
              right: 16,
              child: IconButton(
                onPressed: onPlayPause,
                icon: Icon(isPlaying ? Icons.pause : Icons.play_arrow, color: Colors.white, size: 28),
                style: IconButton.styleFrom(backgroundColor: Colors.black.withOpacity(0.5), shape: const CircleBorder()),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class LogWidget extends StatelessWidget {
  final DataProvider dataProvider;
  final String warehouseName;

  const LogWidget({
    super.key,
    required this.dataProvider,
    required this.warehouseName,
  });

  @override
  Widget build(BuildContext context) {
    final logs = dataProvider.warehouseLogs[warehouseName] ?? [];
    return Expanded(
      child: Card(
        elevation: 4,
        shadowColor: Colors.black12,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Padding(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.list_alt, color: Colors.blue),
                  SizedBox(width: 8),
                  Text('系统交互日志', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.black87)),
                ],
              ),
              const SizedBox(height: 16),
              const Divider(height: 1),
              const SizedBox(height: 8),
              Expanded(
                child: ListView.separated(
                  separatorBuilder: (context, index) => const Divider(color: Color(0xFFEEEEEE)),
                  itemCount: logs.length,
                  itemBuilder: (context, index) {
                    final log = logs[index];
                    IconData iconData = Icons.info_outline;
                    Color iconColor = const Color(0xff525f7f);
                    if (log['level'] == 'WARNING') { iconData = Icons.warning_amber_rounded; iconColor = Colors.red; }
                    else if (log['level'] == 'SUCCESS') { iconData = Icons.check_circle_outline; iconColor = Colors.green; }
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(iconData, color: iconColor, size: 22),
                      title: Text(log['message'] ?? '', style: TextStyle(color: iconColor, fontSize: 14, fontWeight: log['level'] == 'WARNING' ? FontWeight.bold : FontWeight.normal)),
                      subtitle: Text(log['time'] ?? '', style: TextStyle(color: Colors.grey.shade500, fontSize: 12)),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class LineChartWidget extends StatelessWidget {
  const LineChartWidget({
    super.key,
    required this.historySpots,
    required this.currentData,
    required this.humiditySpots,
    required this.tempHistoryList,
    required this.humHistoryList,
    required this.warehouseName,
    required this.dataProvider,
  });

  final List<FlSpot> historySpots;
  final Map<String, dynamic> currentData;
  final List<FlSpot> humiditySpots;
  final List<Map<String, dynamic>> tempHistoryList;
  final List<Map<String, dynamic>> humHistoryList;
  final String warehouseName;
  final DataProvider dataProvider;

  @override
  Widget build(BuildContext context) {
    // 预警判断
    bool isTempWarning = currentData['temperature'] > 30.0;
    bool isHumWarning = currentData['humidity'] > 70.0;
      
    // 🔥 新增：获取当前已显示的点数
    int displayedPoints = dataProvider.getDisplayedPointsCount(warehouseName);
    // 计算当前图表的最大 X 值（从 0 开始，所以是 displayedPoints - 1）
    double currentMaxX = (displayedPoints - 1).toDouble();
  
    // 🔥 核心修复：精准匹配标签，只在数据点实际存在的 x 值显示
    // 🔥 核心修复：调整标签 padding，让标签往下移动
    Widget _buildTimeLabel(double value, bool isTemp) {
      // 🔥 修改：只在整数 x 值且小于当前最大 X 值时显示标签
      if (value != value.round() || value > currentMaxX) return const SizedBox();
      String time = dataProvider.getTimeByX(warehouseName, value, isTemp);
      return Align(
        alignment: Alignment.topCenter,
        child: Transform.rotate(
          angle: -60 * 3.14 / 180,
          child: Padding(
            // 🔥 核心修改：把 top: 8 改为 bottom: 15，让标签往下移动
            padding: const EdgeInsets.only(top:8,bottom: 15),
            child: Text(
              time,
              style: const TextStyle(
                fontSize: 8,
                height: 1.0,
                letterSpacing: -0.6,
              ),
            ),
          ),
        ),
      );
    }

    return Card(
      elevation: 4,
      shadowColor: Colors.black12,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.show_chart, color: Colors.orange),
                SizedBox(width: 8),
                Text('温湿度实时趋势 (近45秒)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.black87)),
              ],
            ),
            const SizedBox(height: 24),
            SizedBox(
              height: 300,
              child: Row(
                children:[
                  // 左侧：温度柱状图
                  Expanded(
                    child: BarChart(
                      BarChartData(
                        // 🔥 核心修复：改用 spaceBetween，配合手动标签控制
                        alignment: BarChartAlignment.spaceBetween,
                        maxY: 40.0,
                        minY: 15.0,
                        barGroups: historySpots.map((spot) {
                          return BarChartGroupData(
                            x: spot.x.toInt(),
                            barRods: [
                              BarChartRodData(
                                toY: spot.y,
                                color: isTempWarning ? Colors.red : Colors.orange,
                                width: 5,
                              ),
                            ],
                          );
                        }).toList(),
                        gridData: FlGridData(
                          show: true,
                          drawVerticalLine: true,
                          getDrawingHorizontalLine: (value) => FlLine(color: const Color(0xFFEEEEEE), strokeWidth: 1),
                        ),
                        titlesData: FlTitlesData(
                          bottomTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              reservedSize: 60,
                              interval: 1,
                              getTitlesWidget: (value, meta) => _buildTimeLabel(value, true),
                            ),
                          ),
                          leftTitles: const AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              reservedSize: 40,
                              interval: 5,
                            ),
                          ),
                          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                        ),
                        borderData: FlBorderData(
                          show: true,
                          border: const Border(
                            bottom: BorderSide(color: Color(0xFFEEEEEE), width: 1),
                            left: BorderSide(color: Color(0xFFEEEEEE), width: 1),
                          ),
                        ),
                        barTouchData: BarTouchData(
                          enabled: true,
                          touchTooltipData: BarTouchTooltipData(
                            getTooltipItem: (group, groupIndex, rod, rodIndex) {
                              String time = dataProvider.getTimeByX(warehouseName, group.x.toDouble(), true);
                              return BarTooltipItem(
                                '$time\n${rod.toY.toStringAsFixed(1)}°C',
                                const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 11),
                              );
                            },
                          ),
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(width: 16),
                  // 右侧：湿度折线图
                  Expanded(
                    child: LineChart(
                      LineChartData(
                        minY: 40.0,
                        maxY: 80.0,
                        // 🔥 新增：动态设置 X 轴范围，实现从右向左逐个显示
                        minX: 0,
                        maxX: currentMaxX,
                        lineBarsData: [
                          LineChartBarData(
                            spots: humiditySpots,
                            isCurved: true,
                            color: isHumWarning ? Colors.red : Colors.blue,
                            barWidth: 3,
                            isStrokeCapRound: true,
                            dotData: FlDotData(
                              show: true,
                              getDotPainter: (spot, percent, barData, index) {
                                // 🔥 修改：只在数据点实际存在时显示圆点
                                if (spot.x > currentMaxX) {
                                  return FlDotCirclePainter(
                                    radius: 0,
                                    color: Colors.transparent,
                                    strokeWidth: 0,
                                    strokeColor: Colors.transparent,
                                  );
                                }
                                return FlDotCirclePainter(
                                  radius: 3.5,
                                  color: isHumWarning ? Colors.red : Colors.blue,
                                  strokeWidth: 1,
                                  strokeColor: Colors.white,
                                );
                              },
                            ),
                            belowBarData: BarAreaData(
                                show: true,
                                color: isHumWarning ? Colors.red.withOpacity(0.1) : Colors.blue.withOpacity(0.1)
                            ),
                          ),
                        ],
                        gridData: FlGridData(show: true, drawVerticalLine: true, getDrawingHorizontalLine: (value) => FlLine(color: const Color(0xFFEEEEEE), strokeWidth: 1)),
                        titlesData: FlTitlesData(
                          bottomTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              reservedSize: 60,
                              interval: 1,
                              getTitlesWidget: (value, meta) => _buildTimeLabel(value, false),
                            ),
                          ),
                          leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: true, reservedSize: 40, interval: 10)),
                          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                        ),
                        borderData: FlBorderData(show: true, border: const Border(bottom: BorderSide(color: Color(0xFFEEEEEE), width: 1), left: BorderSide(color: Color(0xFFEEEEEE), width: 1))),
                        clipData: const FlClipData.all(),
                        lineTouchData: LineTouchData(
                          enabled: true,
                          touchTooltipData: LineTouchTooltipData(
                            getTooltipItems: (touchedSpots) {
                              return touchedSpots.map((spot) {
                                String time = dataProvider.getTimeByX(warehouseName, spot.x, false);
                                return LineTooltipItem(
                                  '$time\n${spot.y.toStringAsFixed(1)}%',
                                  const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 11),
                                );
                              }).toList();
                            },
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            //const SizedBox(height: 2),
            Center(
              child: Text(
                '数据每 3 秒更新一次，从右向左逐个显示，满 15 个点后滑动更新',
                style: TextStyle(color: Colors.grey.shade600, fontSize: 14),
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SensorCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String value;
  final Color color;
  const _SensorCard({required this.icon, required this.title, required this.value, required this.color});
  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 4,
      shadowColor: Colors.black12,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      color: color.withOpacity(0.05),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: color.withOpacity(0.1), shape: BoxShape.circle),
              child: Icon(icon, color: color, size: 28),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(title, style: TextStyle(color: Colors.grey.shade700, fontSize: 13)),
                  const SizedBox(height: 6),
                  Text(value, style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: color, height: 1.2)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}