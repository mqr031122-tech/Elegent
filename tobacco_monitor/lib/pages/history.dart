import 'package:flutter/material.dart';
import 'package:dio/dio.dart';

class HistoryPage extends StatefulWidget {
  final String warehouseName;
  const HistoryPage({super.key, required this.warehouseName});

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  final Dio _dio = Dio();
  List<dynamic> _historyData = [];
  bool _isLoading = true;
  int _currentPage = 1;
  int _totalPages = 1;
  int _totalRecords = 0;

  @override
  void initState() {
    super.initState();
    _fetchHistory();
  }

  Future<void> _fetchHistory() async {
    setState(() => _isLoading = true);
    try {
      Response response = await _dio.get(
        'http://127.0.0.1:5000/api/history/${widget.warehouseName}',
        queryParameters: {'page': _currentPage, 'per_page': 20},
      );

      if (response.data['code'] == 200) {
        setState(() {
          _historyData = response.data['data'];
          _totalPages = response.data['pages'];
          _totalRecords = response.data['total'];
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("加载失败：${e.toString()}")),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        title: Text('${widget.warehouseName} - 历史数据', style: const TextStyle(fontWeight: FontWeight.bold)),
        elevation: 1,
        backgroundColor: Colors.white,
        foregroundColor: Colors.black87,
      ),
      body: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Card(
          elevation: 4,
          shadowColor: Colors.black12,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: Padding(
            padding: const EdgeInsets.all(20.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.history, color: Colors.blue),
                        SizedBox(width: 8),
                        Text('历史数据记录', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
                      ],
                    ),
                    Text(
                      '共 $_totalRecords 条记录',
                      style: TextStyle(color: Colors.grey.shade600, fontSize: 14),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const Divider(height: 1),
                const SizedBox(height: 16),

                // 表头
                _buildTableHeader(),
                const Divider(height: 1),

                // 数据列表
                Expanded(
                  child: _isLoading
                      ? const Center(child: CircularProgressIndicator(color: Colors.blue))
                      : ListView.separated(
                    separatorBuilder: (context, index) => const Divider(color: Color(0xFFEEEEEE)),
                    itemCount: _historyData.length,
                    itemBuilder: (context, index) {
                      final record = _historyData[index];
                      return _buildTableRow(record);
                    },
                  ),
                ),

                // 分页控件
                const SizedBox(height: 16),
                _buildPagination(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTableHeader() {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 12.0),
      child: Row(
        children: [
          Expanded(flex: 3, child: Text('时间', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14))),
          Expanded(flex: 2, child: Text('温度(℃)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14))),
          Expanded(flex: 2, child: Text('湿度(%)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14))),
          Expanded(flex: 2, child: Text('病虫害', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14))),
          Expanded(flex: 2, child: Text('状态', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14))),
        ],
      ),
    );
  }

  Widget _buildTableRow(dynamic record) {
    bool isWarning = record['isWarning'];
    bool hasPest = record['hasPest'];

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10.0),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: Text(
              record['timestamp'],
              style: TextStyle(fontSize: 13, color: Colors.grey.shade700),
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              '${record['temperature']}',
              style: TextStyle(
                fontSize: 13,
                color: record['temperature'] > 30 ? Colors.red : Colors.black87,
                fontWeight: record['temperature'] > 30 ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              '${record['humidity']}',
              style: TextStyle(
                fontSize: 13,
                color: record['humidity'] > 70 ? Colors.red : Colors.black87,
                fontWeight: record['humidity'] > 70 ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              hasPest ? '发现异常' : '安全',
              style: TextStyle(
                fontSize: 13,
                color: hasPest ? Colors.red : Colors.green,
                fontWeight: hasPest ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ),
          Expanded(
            flex: 2,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: isWarning ? Colors.red.withOpacity(0.1) : Colors.green.withOpacity(0.1),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                isWarning ? '告警' : '正常',
                style: TextStyle(
                  fontSize: 12,
                  color: isWarning ? Colors.red : Colors.green,
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPagination() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        ElevatedButton(
          onPressed: _currentPage > 1
              ? () {
            setState(() => _currentPage--);
            _fetchHistory();
          }
              : null,
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.blue,
            foregroundColor: Colors.white,
          ),
          child: const Text('上一页'),
        ),
        const SizedBox(width: 16),
        Text(
          '第 $_currentPage / $_totalPages 页',
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
        ),
        const SizedBox(width: 16),
        ElevatedButton(
          onPressed: _currentPage < _totalPages
              ? () {
            setState(() => _currentPage++);
            _fetchHistory();
          }
              : null,
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.blue,
            foregroundColor: Colors.white,
          ),
          child: const Text('下一页'),
        ),
      ],
    );
  }
}