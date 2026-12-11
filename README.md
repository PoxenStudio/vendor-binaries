# vendor-binaries

mybooks 桌面版安装包用到的第三方二进制镜像。只做**原样转发**，不重新打包、不修改内容。

## 为什么有它

上游下载域名（尤其 www.gyan.dev）会整站 503，直接让 CI 构建失败；这里提供固定版本的副本，mybooks 的
`desktop/installer/fetch_vendor.{ps1,py}` 先从这里取，失败才回落上游。

## 资产布局

每个组件一个 tag，资产名与上游完全一致（mybooks 按文件名匹配固定 sha256，改名会直接失败）：

| tag | 内容 |
| --- | --- |
| `calibre-7.6.0` | Windows 便携安装器、macOS dmg、Linux x86_64 / arm64 txz |
| `ffmpeg-9.1` | gyan.dev essentials zip（Windows 用 ffmpeg/ffprobe） |
| `ffmpeg-static-b6.1.1` | darwin/linux × arm64/x64 的 ffmpeg、ffprobe、LICENSE |

每个 release 附 `SHA256SUMS.txt`。

## 用法

```bash
bash publish.sh           # 下载校验后创建/更新 release 并上传（需 gh）
bash publish.sh stage     # 只下载到 assets/<tag>/ 并校验 sha256
```

`assets/` 已在 .gitignore 里，二进制不进 git 历史，只走 Release 资产。

## 升级组件

1. 改 `publish.sh` 顶部的版本号和 `expected_sha` 里的哈希；
2. 改 mybooks 里的 `desktop/installer/fetch_vendor.ps1`（`$FfmpegVersion`、`$Sha256`）与
   `desktop/installer/fetch_vendor.py`（`SHA256`）；
3. `bash publish.sh publish`。

## 许可

calibre 为 GPL-3.0，gyan.dev FFmpeg 与 eugeneware/ffmpeg-static 为 GPL 构建，均为未修改的官方产物，
源码地址写在各自 release 说明里。下游安装包内随带 GPL 全文与来源说明。
