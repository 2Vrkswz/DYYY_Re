<p align="center">
  <img src="Screenshots/DYYY_poster.png" alt="DYYY_Re Poster" />
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Version-3.0.0--5-0BDF9A?style=flat&labelColor=black" />
  <img src="https://img.shields.io/badge/Platform-iOS%2014.0%2B-black?style=flat&labelColor=black" />
  <img src="https://img.shields.io/badge/App-%E6%8A%96%E9%9F%B3%2041.7.0-black?style=flat&labelColor=black" />
  <img src="https://img.shields.io/badge/License-MIT-blue?style=flat&labelColor=black" />
  <a href="https://t.me/Zanedev_1"><img src="https://img.shields.io/badge/Telegram-%40Zanedev__1-26A5E4?style=flat&labelColor=black" /></a>
</p>

# DYYY_Re

基于开源项目 [huami1314/DYYY](https://github.com/huami1314/DYYY) 与 [Wtrwx/DYYY](https://github.com/Wtrwx/DYYY) 二次适配维护的抖音 iOS 增强插件（Theos / Logos Tweak），已针对 **抖音 iOS 41.7.0** 完成全面适配与多项修复优化。

> **免责声明**：本项目仅供逆向学习与技术研究交流使用，严禁用于任何商业用途，请于下载后 24 小时内自觉删除。

## 目录
- [主要特性与 41.7.0 适配亮点](#主要特性与-4170-适配亮点)
- [安装与使用](#安装与使用)
- [发布频道与问题反馈](#发布频道与问题反馈)
- [经典图标包](#经典图标包)
- [远程配置与解析接口](#远程配置与解析接口)
- [本地构建与 GitHub Actions](#本地构建与-github-actions)
- [更新日志](#更新日志)
- [致谢与贡献者](#致谢与贡献者)
- [许可证](#许可证)

## 主要特性与 41.7.0 适配亮点

- **顶部模糊搜索**：设置主页顶部内置搜索栏，支持关键词、备注、全拼、拼音首字母与无序模糊搜索，搜索结果页可直接切换开关。
- **自动连播快捷按钮**：支持自由悬浮或直接嵌入右侧点赞/收藏操作栏（保持原生间距与缩放联动），内置重绘经典风格图标并支持自定义开启/关闭态图标与大小。
- **快捷入口升级**：支持双指长按、首页左侧边栏、我的页右侧边栏及抖音设置页进入 `DYYY_Re` 设置；清除/恢复配置不再重复弹出免责协议。
- **ABTest 一级目录**：ABTest 独立至设置一级目录并提供总开关控制，支持覆写、替换及远程配置拉取。
- **41.7.0 深度修复**：
  - 修复视频昵称/文案偶发性漏缩放及底部合集条误缩放错位；
  - 修复开启「首页净化」「首页全屏」后，私聊分享视频抬高、作者主页视频错位及底栏合集条异常；
  - 修复「设置全局透明」对视频进度条与进度时间标签不生效的问题；
  - 修复评论区毛玻璃白块、长按评论分享联系人弹窗及大量 41.7.0 Swift UI 失效项；
  - 新增「隐藏直播推荐卡片」、拆分「隐藏左侧边栏（保留点击）」与「移除左侧边栏」，并为全部隐藏项补充清晰功能备注。

## 安装与使用

### 1. 非越狱 / 自签注入（推荐）
从 [Releases](../../releases) 或 [Telegram 频道](https://t.me/Zanedev_1) 获取独立 `DYYY_Re.*.dylib`（已配置 `@rpath`，无 Substrate 依赖），使用常见签名/注入工具注入至抖音 41.7.0 IPA 后安装即可。

### 2. 越狱设备
下载对应环境的 `.deb` 安装包（支持 rootful / rootless / roothide），通过 Sileo / Zebra / Filza 安装并注销重启抖音。

### 进入设置页
- 在视频播放界面 **双指长按**
- 点击首页左侧边栏 / 我的页右侧边栏内的 **DYYY** 快捷入口
- 打开 **抖音设置 → DYYY_Re**

## 发布频道与问题反馈

- **Telegram 适配发布频道**：[@Zanedev_1](https://t.me/Zanedev_1)
- 欢迎在 [GitHub Issues](../../issues) 或频道留言反馈 Bug 与功能建议（提交问题时请尽量附上抖音版本号、系统版本与截图）。

## 经典图标包

仓库内置 [`Icons/经典图标/`](Icons/经典图标/)，包含统一线条风格的点赞、收藏、评论、分享与自动连播（开启/关闭）图标，可在 **界面设置 → 图标自定义** / **悬浮按钮 → 自动连播** 中直接选用。

## 远程配置与解析接口

### 远程配置
支持通过远程 JSON 批量下发配置（详见 `DYYYConstants.h`）：

```json
{
  "mode": "DYYY_MODE_PATCH",
  "data": {
    "ExampleKey": true
  }
}
```

`mode` 可选 `DYYY_MODE_PATCH`（默认补丁模式）或 `DYYY_MODE_REPLACE`（替换模式）。

### 解析下载接口字段说明

| 字段名       | 类型       | 说明                               |
| ------------ | ---------- | ---------------------------------- |
| `video_list` | 对象数组   | 多清晰度选项，含 `url` 和 `level`  |
| `videos`     | 字符串数组 | 多个视频资源的 URL 集合            |
| `video_url`  | 字符串     | 单个视频资源 URL（优先使用）       |
| `video`      | 字符串     | 单个视频资源 URL（备用字段）       |
| `url`        | 字符串     | 通用资源 URL（视频优先）           |
| `cover`      | 字符串     | 封面图 URL（主字段）               |
| `pics`       | 字符串     | 封面图 URL（备用字段）             |
| `music`      | 字符串     | 背景音乐 URL（主字段）             |
| `music_url`  | 字符串     | 背景音乐 URL（备用字段）           |
| `images`     | 字符串数组 | 附加图片资源集合                   |
| `img`        | 字符串数组 | 附加图片资源集合（备用字段）       |

## 本地构建与 GitHub Actions

### 使用 Theos 构建 `.deb`

```bash
# Rootful
make clean package FINALPACKAGE=1

# Rootless
make clean package SCHEME=rootless FINALPACKAGE=1

# Roothide
make clean package SCHEME=roothide FINALPACKAGE=1
```

### GitHub Actions 自动构建与发版
- 每次推送到 `main` 分支或手动触发 `workflow_dispatch`，自动构建 rootful / rootless / roothide `.deb` 及独立自签 `.dylib` 并上传为 Actions Artifacts。
- 推送以 `v` 开头的标签（例如 `git tag v3.0.0-1 && git push origin v3.0.0-1`），自动创建 GitHub Release 并附带全部构建产物。

## 更新日志

完整版本记录请参阅 [CHANGELOG.md](CHANGELOG.md)。

## 致谢与贡献者

感谢上游开源项目 [huami1314/DYYY](https://github.com/huami1314/DYYY)、[Wtrwx/DYYY](https://github.com/Wtrwx/DYYY)、[cookieodd/AWECommentAudioTweak](https://github.com/cookieodd/AWECommentAudioTweak) 以及所有历史贡献者的付出：

<table>
  <tr>
    <td align="center"><a href="https://github.com/huami1314"><img src="https://github.com/huami1314.png?size=120" width="80px;" height="80px;" alt="huami1314"/></a><br /><sub><b>huami1314</b></sub></td>
    <td align="center"><a href="https://github.com/Wtrwx"><img src="https://github.com/Wtrwx.png?size=120" width="80px;" height="80px;" alt="Wtrwx"/></a><br /><sub><b>Wtrwx</b></sub></td>
    <td align="center"><a href="https://github.com/lihebgyee"><img src="https://github.com/lihebgyee.png?size=120" width="80px;" height="80px;" alt="lihebgyee"/></a><br /><sub><b>lihebgyee</b></sub></td>
    <td align="center"><a href="https://github.com/wahha2003"><img src="https://github.com/wahha2003.png?size=120" width="80px;" height="80px;" alt="wahha2003"/></a><br /><sub><b>wahha2003</b></sub></td>
    <td align="center"><a href="https://github.com/Nathalie-Annis"><img src="https://github.com/Nathalie-Annis.png?size=120" width="80px;" height="80px;" alt="Nathalie-Annis"/></a><br /><sub><b>Nathalie-Annis</b></sub></td>
  </tr>
  <tr>
    <td align="center"><a href="https://github.com/PaTTeeL"><img src="https://github.com/PaTTeeL.png?size=120" width="80px;" height="80px;" alt="PaTTeeL"/></a><br /><sub><b>PaTTeeL</b></sub></td>
    <td align="center"><a href="https://github.com/lihyee"><img src="https://github.com/lihyee.png?size=120" width="80px;" height="80px;" alt="lihyee"/></a><br /><sub><b>lihyee</b></sub></td>
    <td align="center"><a href="https://github.com/wwg135"><img src="https://github.com/wwg135.png?size=120" width="80px;" height="80px;" alt="wwg135"/></a><br /><sub><b>wwg135</b></sub></td>
    <td align="center"><a href="https://github.com/CW-1024"><img src="https://github.com/CW-1024.png?size=120" width="80px;" height="80px;" alt="CW-1024"/></a><br /><sub><b>CW-1024</b></sub></td>
    <td align="center"><a href="https://github.com/Wangin1996"><img src="https://github.com/Wangin1996.png?size=120" width="80px;" height="80px;" alt="Wangin1996"/></a><br /><sub><b>Wangin1996</b></sub></td>
  </tr>
  <tr>
    <td align="center"><a href="https://github.com/Patickhuang"><img src="https://github.com/Patickhuang.png?size=120" width="80px;" height="80px;" alt="Patickhuang"/></a><br /><sub><b>Patickhuang</b></sub></td>
    <td align="center"><a href="https://github.com/zhaoyuedong"><img src="https://github.com/zhaoyuedong.png?size=120" width="80px;" height="80px;" alt="zhaoyuedong"/></a><br /><sub><b>zhaoyuedong</b></sub></td>
    <td align="center"><a href="https://github.com/Huangbai233"><img src="https://github.com/Huangbai233.png?size=120" width="80px;" height="80px;" alt="Huangbai233"/></a><br /><sub><b>Huangbai233</b></sub></td>
    <td align="center"><a href="https://github.com/fries0710"><img src="https://github.com/fries0710.png?size=120" width="80px;" height="80px;" alt="fries0710"/></a><br /><sub><b>fries0710</b></sub></td>
    <td align="center"><a href="https://github.com/msm8976"><img src="https://github.com/msm8976.png?size=120" width="80px;" height="80px;" alt="msm8976"/></a><br /><sub><b>msm8976</b></sub></td>
  </tr>
  <tr>
    <td align="center"><a href="https://github.com/xiangfeidexiaohuo"><img src="https://github.com/xiangfeidexiaohuo.png?size=120" width="80px;" height="80px;" alt="xiangfeidexiaohuo"/></a><br /><sub><b>xiangfeidexiaohuo</b></sub></td>
    <td align="center"><a href="https://github.com/Mieing"><img src="https://github.com/Mieing.png?size=120" width="80px;" height="80px;" alt="Mieing"/></a><br /><sub><b>Mieing</b></sub></td>
    <td align="center"><a href="https://github.com/invalidunit"><img src="https://github.com/invalidunit.png?size=120" width="80px;" height="80px;" alt="invalidunit"/></a><br /><sub><b>invalidunit</b></sub></td>
    <td align="center"><a href="https://github.com/ways0210"><img src="https://github.com/ways0210.png?size=120" width="80px;" height="80px;" alt="ways0210"/></a><br /><sub><b>ways0210</b></sub></td>
    <td align="center"><a href="https://github.com/woqunimaxr"><img src="https://github.com/woqunimaxr.png?size=120" width="80px;" height="80px;" alt="woqunimaxr"/></a><br /><sub><b>woqunimaxr</b></sub></td>
  </tr>
  <tr>
    <td align="center"><a href="https://github.com/Sini921"><img src="https://github.com/Sini921.png?size=120" width="80px;" height="80px;" alt="Sini921"/></a><br /><sub><b>Sini921</b></sub></td>
    <td align="center"><a href="https://github.com/cbjn"><img src="https://github.com/cbjn.png?size=120" width="80px;" height="80px;" alt="cbjn"/></a><br /><sub><b>cbjn</b></sub></td>
    <td align="center"><a href="https://github.com/huami1214"><img src="https://github.com/huami1214.png?size=120" width="80px;" height="80px;" alt="huami1214"/></a><br /><sub><b>huami1214</b></sub></td>
    <td align="center"><a href="https://github.com/wangliang12138"><img src="https://github.com/wangliang12138.png?size=120" width="80px;" height="80px;" alt="wangliang12138"/></a><br /><sub><b>wangliang12138</b></sub></td>
    <td align="center"><a href="https://github.com/jiuwei95"><img src="https://github.com/jiuwei95.png?size=120" width="80px;" height="80px;" alt="jiuwei95"/></a><br /><sub><b>jiuwei95</b></sub></td>
  </tr>
  <tr>
    <td align="center"><a href="https://github.com/plplpmmmmh"><img src="https://github.com/plplpmmmmh.png?size=120" width="80px;" height="80px;" alt="plplpmmmmh"/></a><br /><sub><b>plplpmmmmh</b></sub></td>
  </tr>
</table>

## 许可证

本项目遵循 [MIT License](LICENSE) 开源协议。
