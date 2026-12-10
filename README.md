# WatchNetTest

独立的 watchOS 测试 App，用于复现 **WatchQQ 在 Apple Watch 独立蜂窝下偶发连接失败**。不依赖 iPhone、不使用 WebSocket、不做 DNS 预检、不改 ATS / 证书。

## 测什么

每轮按顺序各发一次 GET（各自独立 ephemeral URLSession，15s 请求超时 / 25s 资源超时）：

1. `https://wq.watchqq-nany.asia/cdn-cgi/trace`
   - 预期 `HTTP 200` 且正文含 `colo=`
   - 只保留 `colo` / `http` / `tls`，**`ip=` 行整行剔除**
2. `https://wq.watchqq-nany.asia/healthz`
   - 预期 `HTTP 200` 且正文为 `{"ok":true,"service":"watchqq"}`

每个请求带独立 `X-Request-ID: <UUID>`；**不带任何凭证**。

## 判定

- **通过**（绿）：HTTP 成功且内容符合预期
- **收到 HTTP 响应但内容异常**（黄）：有状态码但内容不对
- **连接失败**（红）：无 HTTP 响应（传输错误）
- **未测试**（灰）

卡片显示 `HTTP 400 · HTML` 这类摘要，详情页看完整字段。

## 记录（本地，最近 20 轮）

原始/最终 URL 的 scheme·host·port·path、重定向链、时间、耗时、状态码、Server、CF-Ray、Via、Content-Type、X-Request-ID、NSError domain/code/underlying、TaskMetrics（isCellular / isProxyConnection / networkProtocolName / TLS 握手），缺失显示「不可用」。正文脱敏后最多 512 字节。

## 构建

本机（Windows）无 Xcode，构建走 GitHub Actions（公开仓库免费 macOS runner）：

```bash
git push   # .github/workflows/build-watch.yml 自动构建，产物 WatchNetTest.zip
```

产物解压得到 `WatchNetTest.app`（unsigned）。

## 真机签名安装（需要 Mac + Xcode）

1. Mac 上 `xcodegen generate`（或直接用仓库里的工程）打开 `WatchNetTest.xcodeproj`；
2. Target `WatchNetTest` → Signing & Capabilities → 勾选 Team，Bundle Identifier 改成你自己的唯一值（如 `com.yourname.watchnettest`）；
3. iPhone 配对目标手表、打开开发者模式；
4. Xcode 选择手表作为运行目标，Run；首次安装后在手表「设置 → 隐私与安全性」允许开发者 App；
5. 装好后按下面「真机测试」执行。

## 真机测试步骤

1. 电脑上先请求 `/healthz`（例如 `curl -H "X-Request-ID: pc-<时间>" https://wq.watchqq-nany.asia/healthz`），确认返回预期 JSON 且 NAS bridge 日志里能搜到同一请求 ID。
2. 手表断开已知 Wi-Fi、让配对 iPhone 离线，确认手表控制中心蜂窝按钮为绿色（蜂窝在用），运行一轮。
3. 手表连 Wi-Fi 再跑一轮作为对照。
4. 若出现 400：记录实际路径、最终 URL、重定向、CF-Ray、页面标题，并检查 NAS 是否有同一 X-Request-ID。NAS 有记录 → 比较它实际返回的状态码；NAS 无记录 → 该次失败记为「尚未确认到达 bridge」，再查 Cloudflare 规则与 Tunnel 回源日志。

## 实测结果表（待真机填写）

| 时间 | 网络 | 端点 | HTTP/错误 | X-Request-ID | NAS 日志 | 判定 |
|---|---|---|---|---|---|---|
| — | 蜂窝 | trace | — | — | — | — |
| — | 蜂窝 | healthz | — | — | — | — |
| — | Wi-Fi | trace | — | — | — | — |
| — | Wi-Fi | healthz | — | — | — | — |

## 服务端

`/healthz` 已在 NAS `watchqq-bridge` 上提供：无需鉴权、`Cache-Control: no-store`、返回固定 JSON，并把 `X-Request-ID` / 路径 / 状态 / 时间写入 bridge 日志（见 `server/CHANGES.md`）。当前部署状态：**已上线**（2026-12-10）。
