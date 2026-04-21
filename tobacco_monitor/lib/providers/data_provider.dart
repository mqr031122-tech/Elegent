import 'package:flutter/material.dart';
import 'dart:async';
import 'package:fl_chart/fl_chart.dart';
import 'package:dio/dio.dart';

class DataProvider extends ChangeNotifier {
  List<Map<String, dynamic>> warehouseList = [];
  // 存储{time: 时间字符串, value: 数值, x: 递增序号}
  Map<String, List<Map<String, dynamic>>> tempHistory = {}; // 温度历史（含时间）
  Map<String, List<Map<String, dynamic>>> humHistory = {};  // 湿度历史（含时间）
  Map<String, List<Map<String, String>>> warehouseLogs = {};
  String lastRefreshTime = "";

  Timer? _timer;
  final Dio _dio = Dio();
  // 🔥 核心：固定展示点个数（15 个点，对应 45 秒）
  static const int MAX_DISPLAY_POINTS = 15;
  static const double X_AXIS_STEP = 1.0;
    
  // 🔥 新增：记录每个仓库已显示的数据点数量
  Map<String, int> _displayedPointsCount = {};

  DataProvider() {
    _initData();
    _startTimer();
  }
  
  // 🔥 新增：获取当前已显示的点数
  int getDisplayedPointsCount(String warehouseName) {
    return _displayedPointsCount[warehouseName] ?? 0;
  }

  String _getCurrentTime() {
    final now = DateTime.now();
    return "${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}:${now.second.toString().padLeft(2, '0')}";
  }

  // 🔥 初始化：直接生成15个带时间的点
  void _initData() {
    warehouseList = [
      {"name": "一号库", "temperature": 24.5, "humidity": 55.0, "isWarning": false, "hasPest": false},
      {"name": "二号库", "temperature": 29.8, "humidity": 70.0, "isWarning": false, "hasPest": false},
      {"name": "三号库", "temperature": 30.2, "humidity": 58.0, "isWarning": true, "hasPest": true},
      {"name": "四号库", "temperature": 23.8, "humidity": 52.0, "isWarning": false, "hasPest": false},
    ];

    for (var w in warehouseList) {
      String name = w['name'];
      double baseTemp = w['temperature'];
      double baseHum = w['humidity'];

      // 🔥 修改：只初始化 1 个点，而不是 15 个点
      List<Map<String, dynamic>> tempList = [];
      List<Map<String, dynamic>> humList = [];
      DateTime now = DateTime.now();
      String timeStr = "${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}:${now.second.toString().padLeft(2, '0')}";
      
      // 只添加第一个点
      tempList.add({
        "x": 0.0,
        "value": baseTemp,
        "time": timeStr
      });
      humList.add({
        "x": 0.0,
        "value": baseHum,
        "time": timeStr
      });
            
      tempHistory[name] = tempList;
      humHistory[name] = humList;
            
      // 🔥 初始化已显示点数为 1
      _displayedPointsCount[name] = 1;

      // 原有日志初始化逻辑
      List<Map<String, String>> initialLogs = [
        {"time": _getCurrentTime(), "level": "INFO", "message": "系统初始化完成，正在连接后端服务器..."}
      ];

      if (w['isWarning'] == true) {
        initialLogs.insert(0, {
          "time": _getCurrentTime(),
          "level": "WARNING",
          "message": "启动检测：温度超标警告！当前温度: ${w['temperature']}°C"
        });
      }
      warehouseLogs[name] = initialLogs;
    }
  }

  void _startTimer() {
    _fetchDataFromRealBackend();
    _timer = Timer.periodic(const Duration(seconds: 3), (timer) {
      _fetchDataFromRealBackend();
    });
  }

  // 🔥 核心：滑动窗口更新数据，逐步增加到 15 个点后保持稳定
  Future<void> _fetchDataFromRealBackend() async {
    try {
      Response response = await _dio.get('http://127.0.0.1:5000/api/warehouses');
  
      if (response.statusCode == 200 && response.data['code'] == 200) {
        List<dynamic> serverDataList = response.data['data'];
  
        for (var serverItem in serverDataList) {
          String name = serverItem['name'];
          double newTemp = serverItem['temperature'].toDouble();
          double newHum = serverItem['humidity'].toDouble();
          bool newPest = serverItem['hasPest'] ?? false;
          bool newWarning = serverItem['isWarning'];
  
          int localIndex = warehouseList.indexWhere((w) => w['name'] == name);
          if (localIndex != -1) {
            double oldTemp = warehouseList[localIndex]['temperature'];
            double oldHum = warehouseList[localIndex]['humidity'];
            bool oldPest = warehouseList[localIndex]['hasPest'] ?? false;
  
            bool oldTempWarning = oldTemp > 30.0;
            bool oldHumWarning = oldHum > 70.0;
            bool oldPestWarning = oldPest;
            bool oldOverallWarning = oldTempWarning || oldHumWarning || oldPestWarning;
  
            bool newTempWarning = newTemp > 30.0;
            bool newHumWarning = newHum > 70.0;
            bool newPestWarning = newPest;
            bool newOverallWarning = newTempWarning || newHumWarning || newPestWarning;
  
            if (newTempWarning && !oldTempWarning) {
              warehouseLogs[name]!.insert(0, {
                "time": _getCurrentTime(), "level": "WARNING",
                "message": "🚨 温度报警：当前温度高达 ${newTemp}℃"
              });
              if (warehouseLogs[name]!.length > 50) {
                warehouseLogs[name]!.removeLast();
              }
            }
            if (newHumWarning && !oldHumWarning) {
              warehouseLogs[name]!.insert(0, {
                "time": _getCurrentTime(), "level": "WARNING",
                "message": "💧 湿度报警：当前湿度高达 ${newHum}%"
              });
              if (warehouseLogs[name]!.length > 50) {
                warehouseLogs[name]!.removeLast();
              }
            }
            if (newPestWarning && !oldPestWarning) {
              warehouseLogs[name]!.insert(0, {
                "time": _getCurrentTime(), "level": "WARNING",
                "message": "🐛 病虫害报警：监控画面发现异常活动"
              });
              if (warehouseLogs[name]!.length > 50) {
                warehouseLogs[name]!.removeLast();
              }
            }
  
            if (!newOverallWarning && oldOverallWarning) {
              warehouseLogs[name]!.insert(0, {
                "time": _getCurrentTime(), "level": "SUCCESS",
                "message": "✅ 警报解除：温度、湿度及病虫害指标均已恢复正常"
              });
            }
  
            warehouseList[localIndex]['temperature'] = newTemp;
            warehouseList[localIndex]['humidity'] = newHum;
            warehouseList[localIndex]['hasPest'] = newPest;
            warehouseList[localIndex]['isWarning'] = newWarning;
  
            // 🔥 1. 生成当前完整实时时间
            DateTime now = DateTime.now();
            String currentTimeStr = "${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}:${now.second.toString().padLeft(2, '0')}";
  
            // 🔥 2. 温度数据滑动窗口更新
            var tempList = tempHistory[name]!;
              
            // 🔥 核心修改：如果还没达到最大点数，就追加；否则移除最旧的点
            if (tempList.length < MAX_DISPLAY_POINTS) {
              // 还在增长阶段：直接追加新点到右侧
              int newX = tempList.length; // 新的 x 坐标
              tempList.add({
                "x": newX * X_AXIS_STEP,
                "value": newTemp,
                "time": currentTimeStr
              });
            } else {
              // 已达到最大点数：进入滑动窗口模式
              tempList.removeAt(0); // 移除最旧的点
              tempList.add({
                "x": 0, // 先占位
                "value": newTemp,
                "time": currentTimeStr
              });
              // 统一重排 x 值：0~14
              for (int i = 0; i < tempList.length; i++) {
                tempList[i]['x'] = i * X_AXIS_STEP;
              }
            }
  
            // 🔥 3. 湿度数据同步滑动窗口更新
            var humList = humHistory[name]!;
              
            if (humList.length < MAX_DISPLAY_POINTS) {
              // 还在增长阶段：直接追加新点到右侧
              int newX = humList.length;
              humList.add({
                "x": newX * X_AXIS_STEP,
                "value": newHum,
                "time": currentTimeStr
              });
            } else {
              // 已达到最大点数：进入滑动窗口模式
              humList.removeAt(0);
              humList.add({
                "x": 0,
                "value": newHum,
                "time": currentTimeStr
              });
              for (int i = 0; i < humList.length; i++) {
                humList[i]['x'] = i * X_AXIS_STEP;
              }
            }
              
            // 🔥 更新已显示点数
            _displayedPointsCount[name] = tempList.length;
          }
        }
        lastRefreshTime = _getCurrentTime();
        notifyListeners();
      }
    } catch (e) {
      print("网络请求失败，请检查 Python 后端是否在运行：$e");
    }
  }

  // 🔥 新增：将带时间的数据转为 FlSpot
  List<FlSpot> getTempFlSpots(String name) {
    return tempHistory[name]?.map((item) => FlSpot(item['x'], item['value'])).toList() ?? [];
  }

  List<FlSpot> getHumFlSpots(String name) {
    return humHistory[name]?.map((item) => FlSpot(item['x'], item['value'])).toList() ?? [];
  }

  // 🔥 新增：根据x值获取对应的时间字符串
  String getTimeByX(String name, double x, bool isTemp) {
    List<Map<String, dynamic>> list = isTemp ? (tempHistory[name] ?? []) : (humHistory[name] ?? []);
    if (list.isEmpty) return "00:00:00";
    var item = list.firstWhere((item) => item['x'] == x, orElse: () => list.last);
    return item['time'] ?? "00:00:00";
  }

  Map<String, dynamic> getWarehouse(String name) {
    return warehouseList.firstWhere(
          (w) => w['name'] == name,
      orElse: () => {
        "name": "未知仓库",
        "temperature": 0.0,
        "humidity": 0.0,
        "isWarning": false,
        "hasPest": false
      },
    );
  }

  // 🔥 新增：公开的刷新方法，供外部调用
  void refreshData() {
    _fetchDataFromRealBackend();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}