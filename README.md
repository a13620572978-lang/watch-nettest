# WatchNetTest

独立 watchOS 网络诊断 App，用于排查 Apple Watch 蜂窝网络访问 Cloudflare Tunnel
（`wq.watchqq-nany.asia`）的间歇性故障。**不依赖 iPhone、不修改现有 WatchQQ 项目。**

## 约束

- Swift + SwiftUI，原生独立 watchOS App（`WKWatchOnly`）
- 无 iPhone Companion、无第三方网络库、无 WebSocket
- 不使用 getaddrinfo 前置检测、不使用自定义 DNS
- 不修改 ATS、不忽略 TLS 证书
- 测试凭证不硬编码（设置页输入，存 `UserDefaults("pingToken")`）

## 测试目标

按顺序逐个请求（禁止并发）：

1. `https://www.apple.com/`
2. `https://www.baidu.com/`
3. `https://www.qq.com/`
4. `https://www.cloudflare.com/cdn-cgi/trace`
5. `https://wq.watchqq-nany.asia/cdn-cgi/trace`
6. `https://wq.watchqq-nany.asia/healthz`
7. `https://wq.watchqq-nany.asia/ping`（附加本地配置的 `k` 凭证）

每个目标使用独立 `URLSessionConfiguration.ephemeral`：

```swift
allowsCellularAccess = true
allowsExpensiveNetworkAccess = true
allowsConstrainedNetworkAccess = true
timeoutIntervalForRequest = 15
timeoutIntervalForResource = 25
urlCache = nil
requestCachePolicy = .reloadIgnoringLocalCacheData
```

## 诊断字段

`URLSessionTaskDelegate.didFinishCollecting` + `URLSessionTaskMetrics` 记录：
开始时间、域名、状态码、DNS/TCP/TLS/TTFB/总耗时、HTTP 版本、是否代理、是否复用、
蜂窝（API 不支持时 N/A）、remoteAddress（N/A）、Server、CF-Ray、Content-Type、
NSError domain/code、UnderlyingError、响应前 512 字节（脱敏）。
CF trace 解析 `colo/http/tls/warp`，不存完整 IP 与凭证。

## 构建

### 本地（macOS）

```bash
brew install xcodegen
bash build.sh
# 产物：dist/WatchNetTest.zip（内含 WatchNetTest.app）
```

### GitHub Actions

push 到 `main` 触发 `.github/workflows/build-watch.yml`，产物为 Actions Artifact。

## 真机安装（watchOS 独立 App）

watchOS 独立 App 无法像 iOS 那样侧载 unsigned ipa，必须：

1. 用 Xcode 打开 `WatchNetTest.xcodeproj`；
2. 在 `Signing & Capabilities` 选自己的 Team；
3. 手表与 Mac 无线配对（Xcode → Devices & Simulators → Pair）；
4. Run 目标选 Apple Watch，直接安装。

免费 Apple ID 也可签名（7 天有效，重签即可）。

## 服务端改动（NAS）

不重建 Tunnel，仍为 `wq.watchqq-nany.asia → http://127.0.0.1:3003`。

在 `/opt/watchqq-bridge/bridge.mjs` 增加：

- `GET /healthz`，返回 `{"ok":true,"service":"watchqq"}`，`Cache-Control: no-store`；
- 每个响应带 `X-Request-ID`，NAS 追加记录到
  `/var/log/watchqq-bridge-requests.log`（时间、ID、path、status）。

修改记录见 `server/CHANGES.md`。

## 界面

- watchOS 深色，每目标一张圆角卡片
- 绿色=成功且内容符合预期；黄色=收到 HTTP 但内容异常；红色=网络/TLS 失败；灰色=未测
- 点击卡片进详情页；支持全部/单独/连续（60s）/停止/历史/清除；保留最近 100 轮

## 验收标准

- 7 个目标逐条产生一条结果，字段齐全（缺失显示 N/A，不判失败）
- 连续测试每轮 60s，仅前台运行
- `/healthz` 200 且 JSON 校验通过
- 服务端日志能按 `X-Request-ID` 与客户端结果对上
