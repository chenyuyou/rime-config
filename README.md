# 个人 Rime 配置

只放个人补丁，不含上游方案与词库。

- 上游：rime-ice（雾凇拼音）→ `~/rime-ice`，git clone 后随时 `git pull`
- 个人层：本仓库，`install.sh` / `install.ps1` 把两层合并到 Rime 用户目录

## 文件分工

| 文件 | 平台 | 作用 |
|---|---|---|
| `default.custom.yaml` | 通用 | 方案列表（只用全拼）、候选 9 个、`Ctrl+;` 切中英标点 |
| `rime_ice.custom.yaml` | 通用 | 雾凇补丁，模糊音默认关闭 |
| `custom_phrase.txt` | 通用 | 置顶短语（Golang、ComfyUI 等） |
| `squirrel.custom.yaml` | macOS 鼠须管 | 微信磨砂玻璃皮 |
| `weasel.custom.yaml` | Windows 小狼毫 | 微信键盘（不透明）+ Fluent 备选 |
| `install.sh` | macOS | 合并上游 + 个人层并重载 |
| `install.ps1` | Windows | 合并上游 + 个人层，调用字号适配并部署 |
| `adapt-font.ps1` | Windows | 读取本机分辨率/缩放/屏幕尺寸，换算字号后部署 |
| `adapt-font.sh` | macOS | 同上，写入 squirrel.custom.yaml 并重载鼠须管 |
| `adapt-font-linux.sh` | Linux | fcitx5 候选框字号，写入 classicui.conf |

## 两个平台的差异

| | macOS（鼠须管） | Windows（小狼毫） |
|---|---|---|
| 用户目录 | `~/Library/Rime` | `%APPDATA%\Rime` |
| 外观文件 | `squirrel.custom.yaml` | `weasel.custom.yaml` |
| 窗口透明/模糊 | 支持（`translucency`） | **不支持**，用不透明近似色 |
| 广色域 `display_p3` | 支持 | 不支持 |
| 圆角、阴影 | `corner_radius` 等 | `style/layout/*` |
| 部署命令 | `Squirrel --reload` | `WeaselDeployer.exe /deploy` |
| 字号 | `font_point` | `font_point` |

磨砂效果是 macOS 窗口能力（vibrancy），小狼毫的候选窗是普通分层窗口，调不出模糊。Windows 侧用的是同色系不透明方案，切换 `style/color_scheme` 可在 `wechat` / `wechat_glass` / `fluent_light` 之间选。

### 关于字号

`font_point` 在两端不是同一个单位：

- 鼠须管（macOS）：`20` = 20 个逻辑像素
- 小狼毫（Windows）：`20` = 20 pt，会再乘 DPI，实际约是 Mac 的 1.33 倍

而且屏幕 PPI 不同，同样的物理字号观感也不同。所以 `adapt-font.ps1` 同时读三项参数，按**物理尺寸**对齐 Mac 的基准：

1. 分辨率（物理像素）
2. 缩放比例（DPI）
3. 显示器物理尺寸（EDID，算出 PPI）

```
Mac 字形物理高度 = 20 × 2 / 224.5 英寸
font_point = 20 × 2 × 72 × ppi / (224.5 × dpi)
```

基准：MacBook Air 13.6"（2560×1664，224.5 ppi），鼠须管 `font_point: 20` @2x。

| 显示器 | PPI | 缩放 | 换算结果 |
|---|---|---|---|
| 24" 1920×1080 | 92 | 100% | 12 |
| 24" 2560×1440 | 123 | 125% | 13 |
| 27" 1920×1080 | 82 | 100% | 11 |
| 27" 2560×1440 | 109 | 100% | 15 |
| 14" 1920×1080 | 157 | 125% | 17 |

换电脑或改缩放后跑一次（`install.ps1` 会自动调用）：

```powershell
powershell -ExecutionPolicy RemoteSigned -File adapt-font.ps1
```

手动覆盖：`adapt-font.ps1 -FontPoint 16`。

macOS 用同样的公式，参数来自 `system_profiler` 和 EDID：

```bash
bash adapt-font.sh
```

注意：

- 物理尺寸对齐假设两台机器观看距离接近；台式机离得远，可按观感 +1~2
- 多显示器时按主屏计算；Rime 的字号是全局的，换屏使用需重跑

### Linux

fcitx5-rime / ibus-rime 与 Windows、macOS 用的是同一套 Rime 方案和词库，但**候选框由输入法框架绘制**，字号不在 Rime 配置里：

- fcitx5：`~/.config/fcitx5/conf/classicui.conf` 的 `Font`
- ibus：由 GTK 主题决定，没有单独配置项

脚本按框架自动处理：

```bash
bash adapt-font-linux.sh                 # fcitx5：换算并写入 classicui.conf
bash adapt-font-linux.sh -FontPoint 14   # 手动指定
```

依赖 `xrandr`、`python3`，用 `xrdb` 或 `gsettings` 读 DPI，物理尺寸取自 `xrandr --verbose` 的 Dimensions。检测到 ibus 时只输出建议，不改配置。

## 新机器

macOS：

```bash
git clone https://github.com/iDvel/rime-ice.git ~/rime-ice
git clone <你的个人仓库> ~/rime-config
bash ~/rime-config/install.sh
```

Windows（PowerShell）：

```powershell
git clone https://github.com/iDvel/rime-ice.git "$HOME\rime-ice"
git clone <你的个人仓库> "$HOME\rime-config"
powershell -ExecutionPolicy RemoteSigned -File "$HOME\rime-config\install.ps1"
```

## 只更新词库

```bash
cd ~/rime-ice && git pull
```

然后重新跑一次对应平台的安装脚本。

## 注意

小狼毫的部署器会把当前样式写回 `weasel.custom.yaml`。如果某次部署后配色变回默认，检查该文件的 `style/color_scheme` 是否被改写，改回 `wechat` 后重启 Weasel 服务即可。
