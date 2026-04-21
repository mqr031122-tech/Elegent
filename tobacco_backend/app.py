from flask import Flask, jsonify, request, make_response
from flask_cors import CORS
from flask_sqlalchemy import SQLAlchemy
import random
from datetime import datetime
import csv
from io import StringIO
from urllib.parse import quote

app = Flask(__name__)
CORS(app)

# 数据库配置
app.config['SQLALCHEMY_DATABASE_URI'] = 'sqlite:///tobacco.db'
app.config['SQLALCHEMY_TRACK_MODIFICATIONS'] = False
db = SQLAlchemy(app)


# ===================== 数据库模型定义 =====================
class User(db.Model):
    id = db.Column(db.Integer, primary_key=True)
    username = db.Column(db.String(80), unique=True, nullable=False)
    password = db.Column(db.String(120), nullable=False)


class TemperatureHumidity(db.Model):
    id = db.Column(db.Integer, primary_key=True)
    warehouse_name = db.Column(db.String(80), nullable=False)
    temperature = db.Column(db.Float, nullable=False)
    humidity = db.Column(db.Float, nullable=False)
    has_pest = db.Column(db.Boolean, default=False)
    is_warning = db.Column(db.Boolean, default=False)
    timestamp = db.Column(db.DateTime, default=datetime.now)


# ===================== 初始化数据库 =====================
with app.app_context():
    db.create_all()
    if not User.query.filter_by(username='admin').first():
        default_user = User(username='admin', password='123456')
        db.session.add(default_user)
        db.session.commit()

# 原有仓库数据
warehouses = [
    {"name": "一号库", "temperature": 24.5, "humidity": 55.0, "hasPest": False, "isWarning": False},
    {"name": "二号库", "temperature": 29.8, "humidity": 68.0, "hasPest": False, "isWarning": False},
    {"name": "三号库", "temperature": 30.2, "humidity": 58.0, "hasPest": True, "isWarning": True},
    {"name": "四号库", "temperature": 23.8, "humidity": 52.0, "hasPest": False, "isWarning": False},
]


# ===================== 接口定义 =====================
# 1. 登录接口
@app.route('/api/login', methods=['POST'])
def login():
    data = request.get_json()
    username = data.get('username')
    password = data.get('password')

    user = User.query.filter_by(username=username, password=password).first()
    if user:
        return jsonify({"code": 200, "message": "登录成功", "data": {"username": username}})
    else:
        return jsonify({"code": 401, "message": "用户名或密码错误"}), 401


# 2. 获取仓库列表
@app.route('/api/warehouses', methods=['GET'])
def get_warehouses():
    for w in warehouses:
        new_temp = w['temperature'] + random.uniform(-0.5, 0.5)
        w['temperature'] = round(max(20.0, min(40.0, new_temp)), 1)

        new_hum = w['humidity'] + random.uniform(-1.0, 1.0)
        w['humidity'] = round(max(40.0, min(80.0, new_hum)), 1)

        if random.random() < 0.05:
            w['hasPest'] = not w['hasPest']

        w['isWarning'] = (w['temperature'] > 30.0) or (w['humidity'] > 70.0) or w['hasPest']

        # 自动保存到数据库
        new_record = TemperatureHumidity(
            warehouse_name=w['name'],
            temperature=w['temperature'],
            humidity=w['humidity'],
            has_pest=w['hasPest'],
            is_warning=w['isWarning']
        )
        try:
            db.session.add(new_record)
            db.session.commit()
        except:
            db.session.rollback()

    return jsonify({"code": 200, "message": "success", "data": warehouses})


# 3. 获取历史数据
@app.route('/api/history/<warehouse_name>', methods=['GET'])
def get_history(warehouse_name):
    page = request.args.get('page', 1, type=int)
    per_page = request.args.get('per_page', 20, type=int)

    records = TemperatureHumidity.query.filter_by(warehouse_name=warehouse_name) \
        .order_by(TemperatureHumidity.timestamp.desc()) \
        .paginate(page=page, per_page=per_page, error_out=False)

    data = [
        {
            "id": r.id,
            "temperature": r.temperature,
            "humidity": r.humidity,
            "hasPest": r.has_pest,
            "isWarning": r.is_warning,
            "timestamp": r.timestamp.strftime("%Y-%m-%d %H:%M:%S")
        } for r in records.items
    ]

    return jsonify({
        "code": 200,
        "data": data,
        "total": records.total,
        "pages": records.pages,
        "current": page
    })


# 4. 🔥 最终修复版：导出CSV（彻底解决所有中文编码问题）
@app.route('/api/export/<warehouse_name>', methods=['GET'])
def export_csv(warehouse_name):
    records = TemperatureHumidity.query.filter_by(warehouse_name=warehouse_name) \
        .order_by(TemperatureHumidity.timestamp.desc()) \
        .all()

    si = StringIO()
    si.write(u'\ufeff')  # 强制BOM，Excel打开不乱码
    writer = csv.writer(si)
    writer.writerow(['时间', '温度(℃)', '湿度(%)', '病虫害', '告警状态'])

    for r in records:
        writer.writerow([
            r.timestamp.strftime("%Y-%m-%d %H:%M:%S"),
            r.temperature,
            r.humidity,
            "是" if r.has_pest else "否",
            "告警" if r.is_warning else "正常"
        ])

    output = make_response(si.getvalue())

    # 🔥 彻底修复：文件名完全使用英文+时间戳，100%避免编码问题
    timestamp = datetime.now().strftime("%Y%m%d_%H%M%S")
    filename = f"warehouse_data_{timestamp}.csv"

    # 🔥 安全设置Header
    output.headers["Content-Disposition"] = f"attachment; filename={filename}"
    output.headers["Content-type"] = "text/csv; charset=utf-8"
    return output


if __name__ == '__main__':
    print("🚀 后端服务启动：http://127.0.0.1:5000")
    print("👤 默认账号：admin / 123456")
    app.run(debug=True, host='0.0.0.0', port=5000)