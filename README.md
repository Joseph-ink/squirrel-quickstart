# Squirrel Quickstart

在 macOS 上快速安装好用的鼠须管：
**雾凇拼音简体词库 + 直接英文输入 + 正常 Caps Lock + Shift 中英切换 + 现代候选窗口**。

本项目面向不想从 Rime 配置项开始研究的用户。安装脚本只组合官方[鼠须管](https://github.com/rime/squirrel)和社区维护的[雾凇拼音](https://github.com/iDvel/rime-ice)，再应用仓库内可审核的三个自定义 YAML 文件。

![候选窗口与按键效果示意](docs/preview.svg)


## 最终体验

- 支持简体中文全拼和英文输入。
- 轻按左或右 `Shift`，在中文和直接英文之间切换。
- `Caps Lock` 只负责英文大小写。
- Caps Lock 打开后，大写字母直接上屏。
- 横向显示 5 个候选，按 `1`–`5` 选词。
- `↓` 或 `=` 下一组候选，`↑` 或 `-` 上一组候选。


## 系统要求

- macOS 13 Ventura 或更高版本。
- 首次安装鼠须管时需要管理员密码。

项目固定到已经验证的版本：

- Squirrel 1.1.2
- Rime Ice `3a543652a42c21904c62bd881d65e987600f0722`

安装脚本会验证两个下载文件的 SHA-256，并验证鼠须管 pkg 的 Apple Installer 签名。

## 安装

### 1. 下载项目

在 GitHub 项目页面选择 **Code → Download ZIP**，解压后打开终端并进入项目目录。

也可以使用 Git 克隆本项目；全新的 macOS 可能会先要求安装 Command Line Tools。

### 2. 运行安装脚本

```bash
chmod +x install.sh
./install.sh
```

不要运行 `sudo ./install.sh`。脚本只会在安装官方鼠须管 pkg 时自行调用一次 `sudo`；用户词库和配置始终以当前用户身份写入。

安装器会依次：

1. 安装已验证的官方鼠须管；
2. 下载固定版本的雾凇拼音；
3. 在临时目录编译配置，确认没有 YAML 或方案错误；
4. 将已有 `~/Library/Rime` 移到带时间戳的备份目录；
5. 安装最终配置并让鼠须管重新部署；
6. 尝试将鼠须管加入 macOS 输入法列表。

如果系统已经安装鼠须管，脚本默认保留现有应用，只替换 Rime 用户配置。要覆盖安装项目验证过的版本：

```bash
./install.sh --reinstall-squirrel
```

只刷新配置和词库：

```bash
./install.sh --config-only
```

### 3. 选择鼠须管

安装结束后，从菜单栏输入法菜单中选择“鼠须管”。

如果没有出现：

1. 打开“系统设置 → 键盘 → 文字输入 → 编辑”；
2. 点按 `+`，简体中文列表内查找并添加鼠须管；

鼠须管官方提示，首次安装需要注销并重新登录。

## 必做：关闭 macOS 对 Caps Lock 的输入法切换

Rime 内已经把 `Caps_Lock` 配置为 `noop`，但 macOS 的输入源设置优先级更高。必须手动关闭系统接管：

1. 打开“系统设置”；
2. 进入“键盘”；
3. 在“文字输入”旁点按“编辑”；
4. “所有输入法”关闭“使用大写锁定键切换‘ABC’输入法”。



## 日常使用

| 按键 | 行为 |
| --- | --- |
| 轻按左/右 `Shift` | 切换 Rime 中文与直接英文 |
| `Shift` + 其他按键 | 普通 Shift 修饰键 |
| `Caps Lock` | 切换英文大小写 |
| `1`–`5` | 选择当前页对应候选 |
| `↓` 或 `=` | 下一组 5 个候选 |
| `↑` 或 `-` | 上一组 5 个候选 |
| `Page Down` / `Page Up` | 下一组 / 上一组候选 |
| `Space` | 选择首个候选 |
| `Esc` | 取消当前输入 |

在已有拼音预编辑内容时轻按 Shift，会先提交当前候选，再切换中英文。这是为了避免拼音丢失。


## 已有配置与备份

安装脚本不会合并已有配置，而是将整个目录安全移动为：

```text
~/Library/Rime.backup-YYYYMMDD-HHMMSS
```


## 项目文件

```text
.
├── install.sh
├── config
│   ├── default.custom.yaml
│   ├── rime_ice.custom.yaml
│   └── squirrel.custom.yaml
├── docs
│   └── preview.svg
├── .github/workflows
│   └── validate.yml
├── LICENSE
└── README.md
```

- `default.custom.yaml`：候选数量、翻页键、中英文切换和全局快捷键。
- `rime_ice.custom.yaml`：仅简体、大写字母直出和方案组件。
- `squirrel.custom.yaml`：候选窗口布局、字号和明暗配色。

这些都是 Rime 的补丁文件，不直接修改雾凇拼音上游文件，因此更容易审查和维护。

## 维护者更新上游版本

不要简单把下载地址改成 `main` 后直接发布。建议：

1. 修改 `install.sh` 顶部的版本、提交和 SHA-256 常量；
2. 在干净的临时用户目录完整编译；
3. 检查 `rime_ice.schema.yaml` 的处理器、过滤器名称是否变化；
4. 验证 Shift、Caps Lock、翻页、纯简体和 Emoji；
5. 在 Intel 与 Apple Silicon、浅色与深色模式下各测试一次；
6. 通过后再发布新版本。

GitHub Actions 会检查安装脚本语法、YAML 语法和仓库中是否意外出现本机用户路径。



## 隐私与网络

- 仓库配置不包含用户名、主目录路径、邮箱、同步 ID 或个人短语。
- 安装过程只从 GitHub 下载鼠须管和雾凇拼音。
- 拼音转换、候选生成和用户词频学习在本机完成。
- 本项目不上传输入内容，也没有自己的遥测服务。

## 上游与许可证

- [Squirrel / 鼠须管](https://github.com/rime/squirrel)：GPL-3.0
- [Rime Ice / 雾凇拼音](https://github.com/iDvel/rime-ice)：GPL-3.0-only

本仓库的安装脚本、补丁配置和文档使用 [MIT License](LICENSE)。脚本运行时下载的上游软件和词库仍分别遵守其原始许可证；本仓库不重新打包这些上游文件。
