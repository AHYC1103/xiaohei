# 简登录 · 服务端 1.0

极简登录服务端，单文件、纯 Python 标准库、SQLite 存储。没有第三方依赖，`python3 app.py` 就能跑。

## 启动

```bash
python3 app.py
```

`UserLoginInfo.db` 不在就建一个，在就直接接着用，数据不动。

```
简登录 服务端 V2
  数据库：.../UserLoginInfo.db（已创建）
  本机：http://127.0.0.1:8000/UserLogin
  内网：http://192.168.x.x:8000/UserLogin
  健康检查：http://192.168.x.x:8000/UserLogin/health
```

端口默认 8000，可用环境变量改：`PORT=9000 python3 app.py`。

## 分工

**客户端负责**：名称字符与长度、密码强度、连点、超时重试。校验不过就别发请求。

**服务端负责**：存、发号、比对哈希。不校验任何格式，收到的内容原样进库。结果只有成功和失败两种。

## 请求

```
POST http://<内网IP>:8000/UserLogin
Content-Type: application/json

["register", "<name>", "<passwd 哈希>"]
["login",    "<name>", "<passwd 哈希>"]
```

`/UserLogin/register`、`/UserLogin/login` 也能用，动作写在地址里时以地址为准。

## 返回

一律 HTTP 200，成败只看数组第一个元素。

| 情况 | 返回 |
| --- | --- |
| 注册成功 | `["success", "0000000000"]` |
| 注册失败（名字被占 / 号发完 / 请求乱） | `["error", ""]` |
| 登录成功 | `["success", "0000000000"]` |
| 登录失败（没这人 / 哈希不对 / 请求乱） | `["error", ""]` |

失败不区分原因，外面看不出某个名字注册没注册，也猜不到号有没有用完。

健康检查：`GET /UserLogin/health` → `["success", "ok"]`

## 数据库

```sql
CREATE TABLE users (
    id         TEXT PRIMARY KEY,     -- 10 位，0000000000 起
    name       TEXT NOT NULL UNIQUE, -- 昵称，唯一
    passwd     TEXT NOT NULL,        -- 客户端算好的哈希，原样存
    created_at INTEGER NOT NULL
)
```

发号：事务里取 `MAX(id)` 加一，`"%010d"` 格式化，整段包在 `BEGIN IMMEDIATE` 里，并发注册不会重号。

## 自测

```bash
curl -X POST http://127.0.0.1:8000/UserLogin \
  -H 'Content-Type: application/json' \
  -d '["register","a1","你的哈希"]'

curl -X POST http://127.0.0.1:8000/UserLogin \
  -H 'Content-Type: application/json' \
  -d '["login","a1","你的哈希"]'
```

## 版本

| 版本 | 说明 |
| --- | --- |
| 1.0 | 首个发布版：注册 / 登录、10 位自增 id、结果只有成功与失败 |
