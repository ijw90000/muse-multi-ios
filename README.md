# 大明 Muse 多开 iOS 版 v1.0.0

muse.ai 网页多开的 iOS 版，对应安卓版 muse-web-multi v1.0.0。
原生 SwiftUI 账号管理，每个账号窗口用独立的
`WKWebsiteDataStore(forIdentifier:)` 持久存储，cookie / localStorage /
IndexedDB / cache 全隔离（对应安卓每槽位独立进程 +
`WebView.setDataDirectorySuffix("accN")`）。要求 iOS 17+。

功能（对照安卓 v1.0.0）：
- 账号列表、新开账号窗口（最多同时 10 个）、账号序号单调递增不复用
- 删除账号清该窗口登录状态/cookie/缓存，其他账号不受影响（左滑或长按）
- 账号改名（iOS 版新增，左滑或长按）
- 窗口内：主页、刷新、前进/后退（左滑手势也可）、切换账号、加载进度
- 文件选择（相册/文件/拍照）、下载保存到文件 App（我的 iPhone → 大明Muse多开）
- 非 http(s) 链接交给系统打开；target=_blank 在同一账号窗口内打开保持隔离
- 切换账号不销毁窗口，回来还是原页面

## 下载
未签名 IPA：`dist/MuseMulti-unsigned.ipa`（本仓直链）。

## 构建（无 Mac）
GitHub Actions macos 云端构建未签名 IPA：`.github/workflows/build-ipa.yml`，
产物 MuseMulti-unsigned.ipa。不走开发者账号。

## SideStore 自签安装（7 天续签）
1. iPhone 装 SideStore（需电脑首次配对一次，或用已装好的 AltStore/SideStore）。
2. 把 MuseMulti-unsigned.ipa 传到 iPhone（文件 App）。
3. SideStore 里点 + 选 IPA，用自己的 Apple ID 签名安装（免费账号 7 天有效）。
4. 设置→通用→VPN与设备管理 信任开发者。
5. 续签：7 天内打开 SideStore 点 Refresh（需与配对电脑同一 Wi-Fi 或开 WireGuard VPN），过期重装即可，数据在 App 内保留（勿删 App）。
