# 个人 Rime 配置

只放个人补丁，不含上游方案与词库。

- 上游：rime-ice（雾凇拼音）→ `~/rime-ice`，git clone 后随时 `git pull`
- 个人层：本仓库，`install.sh` 把两层合并到 Rime 用户目录

## 新机器

```bash
git clone https://github.com/iDvel/rime-ice.git ~/rime-ice
git clone <你的个人仓库> ~/rime-config
bash ~/rime-config/install.sh
```

## 只更新词库

```bash
cd ~/rime-ice && git pull
bash ~/rime-config/install.sh
```
