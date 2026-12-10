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
| `adapt-font.ps1` | Windows | 读取本机分辨率/缩放，换算字号后部署 |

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

所以 Windows 端不能直接照抄 Mac 的数值。`adapt-font.ps1` 的做法是：读取主屏分辨率和缩放，算出逻辑高度，按「与 Mac 相同的屏高占比」换算：

```
font_point = 20 × 逻辑高度 / 956 × 0.75
```

100% 缩放（96 DPI）时再乘 0.85：系统 UI 没有放大，按屏高比例算出的候选字会明显偏大。

基准是 MacBook Air 13.6" 默认缩放（逻辑 1470×956）下的 `font_point: 20`。几个常见结果：

| 显示器 | 逻辑高度 | 换算结果 |
|---|---|---|
| 2560×1440 @125% | 1152 | 18 |
| 1920×1080 @100% | 1080 | 14 |
| 1920×1080 @125% | 864 | 14 |
| 3840×2160 @150% | 1440 | 23 |

换电脑或改缩放后，跑一次即可：

```powershell
powershell -ExecutionPolicy RemoteSigned -File adapt-font.ps1
```

也可以手动指定：`adapt-font.ps1 -FontPoint 16`。

注意：宽屏或超宽屏按高度换算会偏小，可按观感 ±1~2 微调。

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
