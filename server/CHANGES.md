# 服务端修改记录（WatchNetTest 相关）

时间：2026-12-10 20:14（Asia/Shanghai）
主机：NAS 192.168.3.210

## 1. watchqq-bridge：新增 /healthz

文件：`/opt/watchqq-bridge/bridge.mjs`

```js
if (req.method === 'GET' && url.pathname === '/healthz') {
  res.writeHead(200, { 'content-type': 'application/json; charset=utf-8', 'cache-control': 'no-store' });
  res.end(JSON.stringify({ ok: true, service: 'watchqq' }));
  return;
}
```

- 位置：`/ping` 路由之前，**免鉴权**
- 响应：`{"ok":true,"service":"watchqq"}`，`Cache-Control: no-store`

## 2. watchqq-bridge：X-Request-ID 与请求日志

每个请求生成 `X-Request-ID`（响应头），并追加记录：

```
/opt/watchqq-bridge/requests.log
格式：<ISO8601> <request-id> <method> <path> <status>
```

## 3. 恢复 wq 的 Cloudflare Tunnel

b155 清理时删除了 wq 的 systemd 单元，2026-12-10 恢复为独立单元：

`/etc/systemd/system/wq-tunnel.service`

```ini
[Unit]
Description=Cloudflare tunnel for WatchQQ (wq)
After=network-online.target
[Service]
User=root
ExecStart=/usr/local/bin/cloudflared --config /root/.cloudflared/config.yml tunnel run
Restart=always
RestartSec=5
[Install]
WantedBy=multi-user.target
```

- 配置沿用 `/root/.cloudflared/config.yml`（未改动）
- `wq.watchqq-nany.asia → http://127.0.0.1:3003`
- 已 `enable --now`

## 4. 验证结果

| 检查 | 结果 |
|---|---|
| `curl http://127.0.0.1:3003/healthz` | 200，JSON 正确，带 `X-Request-ID`、`no-store` |
| `curl https://wq.watchqq-nany.asia/healthz` | 200，JSON 正确 |
| `wq-tunnel.service` | active |
| `requests.log` | 已按 X-Request-ID 记录 |

## 5. 回滚

```bash
# bridge：恢复备份
cd /opt/watchqq-bridge
cp bridge.mjs.bak-<时间戳> bridge.mjs
systemctl restart watchqq-bridge

# tunnel：停用
systemctl disable --now wq-tunnel.service
```

> 未改动 LLBot：`ws://127.0.0.1:3001` 与现有 WatchQQ 逻辑不受影响。
