# 乱莺剑铸魂优化

**Mod Menu 兼容分支**：`git clone --branch feat/modmenu-config https://github.com/GaliKuai/PBZP2Routes.git`。兼容包在[独立预发布](https://github.com/GaliKuai/PBZP2Routes/releases/tag/v2.0.0-modmenu.1)，不替换原 2.0.0 正式版。官方前置最新核实为 1.5.0；仓库保留官方来源和校验信息。作者不允许转载框架，首次下载可能需要 Nexus 登录，由 agent 完成下载后传给安装器自动部署。已有完整 1.3.0+ 框架和玩家配置保留。


游戏内 Mod Menu 现可配置全部13项设置，菜单为「乱莺剑 · 配置（重启生效）」。**保存后完全退出并重启游戏生效。** 旧JSON保留为备用，菜单已保存的字段优先；详见[Mod Menu配置说明](ModMenu配置说明.md)。兼容版只发布在 `feat/modmenu-config`，主分支不变；本分支安装器会部署菜单入口并检查/补装前置，详见 [Agent 安装说明](AGENTS.md)。

《影之刃零》Windows Steam 版的 UE4SS MOD。版本 **2.0.0**，本体采用 [MIT 许可证](LICENSE)。

- 铸魂后，鸣剑与切刀均可接入五段重攻击循环 `P2_BB → B → BB → BBB → P2_AB`。
- 修正铸魂连招指定节点的剑气触发条件。适用的杀气费用默认按原生费用的 80% 计算。
- 保留 P2_BB 追击和鸣剑后撤调校。在支持的战斗处决条件下混合铸魂前后的处决动作。
- 发布包提供游戏外中文配置工具。杀气消耗、鸣剑后撤、追击范围和追击时序共 13 项可调，见[配置说明](配置说明.md)。

## 安装

- **交给 AI 安装**。将本仓库的 Git 地址交给 AI，让它按 `AGENTS.md` 识别游戏目录、安装并核验。参考 Steam 构建为 `26936481`。
- **UE MM 管理器**。从 [v2.0.0 Release](https://github.com/GaliKuai/PBZP2Routes/releases/tag/v2.0.0) 下载 `Luanying_2.0.0_Mod_Only.zip`，在管理器中导入完整 ZIP。
- **手动安装**。先退出游戏与 MOD 管理器，保留旧配置。使用已适配当前游戏的 UE4SS（含 `UEHelpers`），将 ZIP 中的 `platform` 合并到 Steam 游戏根目录。旧版本请先移出 `ue4ss/Mods`，更新后把原 `config.json` 放回。

首次启动进入存档后，装备已铸魂的乱莺剑。分别从鸣剑和切刀起手，以游戏原有重攻击键验证循环；修改数值后重启游戏。故障排查与回滚见 [AGENTS.md](AGENTS.md)。

安装器隔离验证：`python tests/test_install_modmenu.py --mod-archive <Luanying_2.0.0_ModMenu_Config_v2.zip> --loader-archive <PBZ参考加载器ZIP> --output <不存在的输出目录>`；可加 `--powershell pwsh.exe`。前置使用合成文件夹夹具，不代表官方 1.5.0 DLL 已实机验收。
