# 简登录 2.1

极简登录服务端，单文件、纯 Python 标准库、SQLite 存储。没有第三方依赖，`python3 app.py` 就能跑。

## 启动

```bash
python3 app.py
```

`UserLoginInfo.db` 不在就建一个，在就直接接着用，数据不动。

```
简登录 服务端 2.1
  数据库：.../UserLoginInfo.db（已创建）
  本机：http://127.0.0.1:8000/UserLogin
  内网：http://192.168.x.x:8000/UserLogin
  健康检查：http://192.168.x.x:8000/UserLogin/health
```

端口默认 8000，可用环境变量改：`PORT=9000 python3 app.py`。

## 分工

**客户端负责**：名称字符与长度、密码强度、连点、超时重试。校验不过就别发请求。

**服务端负责**：存、发号、比对哈希，并对名称格式做兜底校验（`^[A-Za-z0-9]{1,63}$`）。密码原样进库，不做二次哈希。失败会带英文原因，客户端翻成中文显示。

## 请求

```
POST http://<内网IP>:8000/UserLogin
Content-Type: application/json

["register", "<name>", "<passwd 哈希>"]
["login",    "<name>", "<passwd 哈希>"]
```

`/UserLogin/register`、`/UserLogin/login` 也能用，动作写在地址里时以地址为准。

## 返回

JSON 数组，第一个元素是 `success` 或 `error`。

| 情况 | HTTP | 返回 |
| --- | --- | --- |
| 注册成功 | 200 | `["success", "0000000000"]` |
| 登录成功 | 200 | `["success", "0000000000"]` |
| 健康检查 | 200 | `["success", "ok"]` |
| 名字已被占用 | 409 | `["error", "Name already taken"]` |
| 名称不合法 | 400 | `["error", "Invalid name"]` |
| 名字或密码错误 | 401 | `["error", "Wrong name or password"]` |
| ID 发完 | 507 | `["error", "No ID left"]` |
| 请求体不是 JSON / 不是数组 / 少于 3 项 / 元素非字符串 / 动作未知 | 400 | `["error", "Invalid request"]` |
| 路径不对（含非 health 的 GET） | 404 | `["error", "Invalid request"]` |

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

## iOS 客户端

`ios/` 是 SwiftUI 工程，按 2.1 协议收发，双击 `ios/SimpleAuth.xcodeproj` 打开。

- 顶栏：深浅色图标 + 登录/注册 分段 + 设置图标
- 登录页：名称、密码、登录
- 注册页：名称（字母数字、< 64 位）、密码（≥ 8 位）、注册；成功后自动登录
- 设置（未登录）：深色模式、接口地址（自动保存）
- 设置（已登录）：账号信息、深色模式、接口地址、退出登录（红底白字）

密码在客户端做 SHA-256，服务端只存哈希、只比对。真机调试把设置页的接口地址改成电脑的局域网 IP，例如 `http://192.168.1.10:8000`。

## 版本

| 版本 | 说明 |
| --- | --- |
| 1.0 | 首个发布版：注册 / 登录、10 位自增 id |
| 2.1 | 返回带英文原因与对应状态码，启动横幅 / `server_version` 统一为 2.1 |
| ios-1.0 | iOS 客户端按 2.1 数组协议重写，三页 + 深浅色 + 接口地址自动保存 |

## 许可证

MIT License，见 [LICENSE](LICENSE)。可以自由使用、修改、商用、再分发，保留版权声明即可，不提供任何担保。

服务端保存的用户数据（`UserLoginInfo.db`）不属于本仓库内容，不在授权范围内。
