#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
简登录 · 服务端 1.0
纯标准库，无第三方依赖。

启动行为：
    找不到 UserLoginInfo.db 就建一个；已经存在就直接用，不动数据。

地址：
    http://<本机内网IP>:8000/UserLogin

请求体（JSON 数组，第一个元素是动作）：
    ["register", "<name>", "<passwd 哈希>"]
    ["login",    "<name>", "<passwd 哈希>"]

响应体（JSON 数组，两个元素）：
    ["success", "<10 位 id>"]
    ["error",   ""]

说明：
    名称格式、密码强度这些校验全部由客户端负责，服务端不查。
    服务端只管三件事：存、发号、比对，结果只有成功和失败两种。
"""

import hmac
import json
import os
import socket
import sqlite3
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import urlparse

# ---------- 配置 ----------

BASE_DIR = os.path.dirname(os.path.abspath(__file__))
DB_PATH = os.environ.get("DB_PATH", os.path.join(BASE_DIR, "UserLoginInfo.db"))
HOST = os.environ.get("HOST", "0.0.0.0")
PORT = int(os.environ.get("PORT", "8000"))

BASE_PATH = "/UserLogin"
ID_SPACE_MAX = 10 ** 10 - 1        # id 从 0000000000 数到 9999999999

OK = "success"
FAIL = "error"


class NameTaken(Exception):
    pass


class NoIDLeft(Exception):
    pass


# ---------- 数据库 ----------

def connect():
    conn = sqlite3.connect(DB_PATH, timeout=10)
    conn.row_factory = sqlite3.Row
    return conn


def prepare_db():
    """没有库就建，有就直接用。返回 True 表示这次是新建的。"""
    freshly_created = not os.path.exists(DB_PATH)
    conn = connect()
    try:
        with conn:
            conn.execute(
                """
                CREATE TABLE IF NOT EXISTS users (
                    id         TEXT PRIMARY KEY,     -- 10 位，0000000000 起
                    name       TEXT NOT NULL UNIQUE, -- 昵称，唯一
                    passwd     TEXT NOT NULL,        -- 客户端算好的哈希，原样存
                    created_at INTEGER NOT NULL
                )
                """
            )
    finally:
        conn.close()
    return freshly_created


def format_id(number):
    return "%010d" % number


def register_user(conn, name, passwd_hash):
    """发一个 10 位 id 并写入。名字重复抛 NameTaken，号用完抛 NoIDLeft。"""
    conn.execute("BEGIN IMMEDIATE")        # 锁住写，并发时不会两个人抢同一个号
    try:
        row = conn.execute("SELECT MAX(id) AS max_id FROM users").fetchone()
        number = int(row["max_id"]) + 1 if row["max_id"] else 0
        if number > ID_SPACE_MAX:
            raise NoIDLeft()

        user_id = format_id(number)
        conn.execute(
            "INSERT INTO users(id, name, passwd, created_at) VALUES (?, ?, ?, ?)",
            (user_id, name, passwd_hash, int(time.time())),
        )
        conn.commit()
        return user_id
    except sqlite3.IntegrityError as exc:
        conn.rollback()
        if "users.name" in str(exc):
            raise NameTaken() from exc
        raise
    except Exception:
        conn.rollback()
        raise


def check_login(conn, name, passwd_hash):
    """对上返回 id，对不上返回 None。"""
    row = conn.execute("SELECT id, passwd FROM users WHERE name = ?", (name,)).fetchone()
    if row is None:
        return None
    if not hmac.compare_digest(str(row["passwd"]), str(passwd_hash)):
        return None
    return row["id"]


# ---------- HTTP ----------

class Handler(BaseHTTPRequestHandler):
    server_version = "SimpleAuth/2.0"
    protocol_version = "HTTP/1.1"

    def do_POST(self):
        path = urlparse(self.path).path.rstrip("/").lower()

        payload = self.read_json()
        if not isinstance(payload, list) or len(payload) < 3:
            return self.reply([FAIL, ""])

        action = str(payload[0]).strip().lower()
        name = payload[1]
        passwd_hash = payload[2]

        if not isinstance(name, str) or not isinstance(passwd_hash, str):
            return self.reply([FAIL, ""])
        if not name or not passwd_hash:
            return self.reply([FAIL, ""])

        # 地址里写动作也行，此时以地址为准
        if path.endswith("/register"):
            action = "register"
        elif path.endswith("/login"):
            action = "login"

        if action == "register":
            return self.handle_register(name, passwd_hash)
        if action == "login":
            return self.handle_login(name, passwd_hash)
        return self.reply([FAIL, ""])

    def do_GET(self):
        if urlparse(self.path).path.rstrip("/") == BASE_PATH + "/health":
            return self.reply([OK, "ok"])
        self.reply([FAIL, ""])

    # ----- 两个动作 -----

    def handle_register(self, name, passwd_hash):
        conn = connect()
        try:
            try:
                user_id = register_user(conn, name, passwd_hash)
            except (NameTaken, NoIDLeft):
                print("  注册失败  {}".format(name), flush=True)
                return self.reply([FAIL, ""])
        finally:
            conn.close()

        print("  注册成功  {:<16} {}".format(name, user_id), flush=True)
        return self.reply([OK, user_id])

    def handle_login(self, name, passwd_hash):
        conn = connect()
        try:
            user_id = check_login(conn, name, passwd_hash)
        finally:
            conn.close()

        if user_id is None:
            print("  登录失败  {}".format(name), flush=True)
            return self.reply([FAIL, ""])

        print("  登录成功  {:<16} {}".format(name, user_id), flush=True)
        return self.reply([OK, user_id])

    # ----- 工具 -----

    def read_json(self):
        try:
            length = int(self.headers.get("Content-Length") or 0)
        except ValueError:
            return None
        if length <= 0:
            return None
        raw = self.rfile.read(length)
        try:
            return json.loads(raw.decode("utf-8"))
        except (UnicodeDecodeError, json.JSONDecodeError):
            return None

    def reply(self, payload):
        """一律 200，成败只看数组第一个元素。"""
        data = json.dumps(payload, ensure_ascii=False).encode("utf-8")
        self.send_response(200)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def log_message(self, fmt, *args):
        print("[{}] {} {}".format(time.strftime("%H:%M:%S"), self.address_string(), fmt % args), flush=True)


def lan_ip():
    try:
        sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        sock.connect(("8.8.8.8", 80))
        ip = sock.getsockname()[0]
        sock.close()
        return ip
    except OSError:
        return "127.0.0.1"


def main():
    created = prepare_db()
    print("简登录 服务端 1.0", flush=True)
    print("  数据库：{} {}".format(DB_PATH, "（新建）" if created else "（已存在，继续）"), flush=True)
    print("  本机：http://127.0.0.1:{}{}".format(PORT, BASE_PATH), flush=True)
    print("  内网：http://{}:{}{}".format(lan_ip(), PORT, BASE_PATH), flush=True)
    print("  健康检查：http://{}:{}{}/health".format(lan_ip(), PORT, BASE_PATH), flush=True)
    print("  Ctrl+C 停止", flush=True)

    server = ThreadingHTTPServer((HOST, PORT), Handler)
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        print("\n已停止", flush=True)
    finally:
        server.server_close()


if __name__ == "__main__":
    main()
