# NixOS 配置

此仓库记录本机 `/etc/nixos` 的系统配置，flake 主机名为 `nixos`。

在 NixOS 上应用仓库里的配置前，用 root 建立 `/var/lib/nixos-secrets/login-password.hash`，将现有配置里的密码哈希写入该文件（单行），并将文件权限设为 `0600`。root 和 limnon 沿用同一份哈希，系统仍由 NixOS 管理账户密码。

仓库包含 Caelestia 和 SDDM 所需的本地资源。`desktop.nix` 还引用本机 Nix store 里的 Rikka、WorkBuddy 和 ChatGPT 构建产物。全新安装或换盘后重建前，需要恢复这些 store 路径或替换对应的软件包定义。
