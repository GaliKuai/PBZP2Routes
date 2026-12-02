# 乱莺剑安装与兼容性排查

适用 Windows Steam 版《影之刃零》（AppID `4115450`）。安装器的参考游戏构建为 `26936481`，检查 `platform/steam/PBZ.exe` 的 SHA-256。

## 从仓库地址安装

1. 将 `https://github.com/GaliKuai/PBZP2Routes.git` 克隆到独立目录。阅读仓库中的 `install.ps1`，并先运行 `powershell.exe -NoProfile -File .\install.ps1 -Mode Diagnose`。Steam 目录识别失败时，在 Steam 选择浏览本地文件，再用 `-GameRoot` 传入游戏根目录。
2. 退出游戏、UE MM 和乱莺剑配置工具。已有 UE MM 条目的安装请走下文的管理器流程。
3. 运行 `powershell.exe -NoProfile -File .\install.ps1`。脚本下载 `v2.0.0` 的 `Luanying_2.0.0_Mod_Only.zip` 并校验 SHA-256：`b66306c93ba414027e8cab8c5fb60c030f8fd018c61d9fee6f840691446cf647`。可用 `-ArchivePath` 传入同一版本的本地 ZIP。脚本按原始字节保留旧 `config.json`，备份位于 `platform/steam/.PBZP2Routes-backups`。
4. 游戏没有 UE4SS 时，脚本安装校验过的 PBZ 加载器及其 `UEHelpers`。已有参考版本的加载器只缺整个 `UEHelpers` 目录时，脚本从同一发行包补上。已有不同版本的加载器可先运行诊断。已下载的兼容加载器 ZIP 可用 `-LoaderArchivePath` 提供。
5. `result=installed` 和 `filesVerified=22` 表示磁盘部署成功。启动游戏进存档，在这一轮 `platform/steam/ue4ss/UE4SS.log` 中检查 `[PBZP2Routes] starting 2.0.0; runtime registered` 和其后的错误。装备已铸魂的乱莺剑，分别做鸣剑起手和切刀起手的重攻击循环测试，再验证剑气和处决。
6. 需撤回时，关闭游戏和管理器并运行 `powershell.exe -NoProfile -File .\install.ps1 -Mode Rollback`，必要时附上同一个 `-GameRoot`。新装时撤下 MOD，升级时恢复上一个备份。UE4SS 和共享 `UEHelpers` 供其他 MOD 使用，会继续保留。

## UE MM 管理器

若管理器中已有本 MOD 条目，或诊断返回 `MANAGER_OWNED`，先备份管理器和游戏副本的 `config.json`，从 Release 下载并验证整个 ZIP，在 UE MM 中导入以更新原条目。核对游戏中只有一个已启用的 `PBZP2Routes`，确认加载器与 `UEHelpers` 可用，再恢复旧配置。配置工具在具备本机联动设置时可同步管理器副本。可在两个位置核对保存结果。回滚使用管理器原有功能或之前的 ZIP 与配置备份。

## 诊断与恢复

| 情况 | 处理 |
| --- | --- |
| `GAME_BUILD` | 记录当前 Steam build 与 EXE SHA-256，找匹配的新版本。若暂时没有新版，停用 MOD 或执行回滚，验证游戏和加载器可独立运行。 |
| `LOADER_PARTIAL`、`LOADER_HELPERS` 或日志没有出现启动行 | 检查正确的游戏根目录、UE4SS 代理 DLL、`ue4ss/UE4SS.dll`、`ue4ss/Mods/shared/UEHelpers/UEHelpers.lua` 及 `enabled.txt`。使用对应游戏构建的加载器修复依赖，再重新诊断。 |
| `MANAGER_OWNED`、`CUSTOM_MOD_PATHS`、`DUPLICATE_MOD` | 检查当前加载器实际使用的 MOD 目录和管理器条目。将旧副本备份到加载目录之外。 |
| `MOD_DISABLED`、`MOD_LIST_JSON_INVALID` | 在管理器或 UE4SS 启用列表确认状态。若清单损坏，先备份，再由原管理方式恢复清单。 |
| `SHA256_MISMATCH`、`RELEASE_ASSET` | 从 `v2.0.0` Release 重取资产，用 `Get-FileHash -Algorithm SHA256` 核对，或将已校验包传给 `-ArchivePath`。 |
| 配置工具正常但游戏未应用 | 确认保存的是当前启用副本的 `config.json`，检查 JSON 与 [配置说明](配置说明.md)，保存后重启。 |
| 启动成功但招式异常 | 使用同一存档依次复现两个起手，记录武器铸魂状态、按键、出错阶段和日志。暂时停用可能改动同一武器或技能的其他 MOD 以定位冲突；组合测试后可逐个恢复。 |

对外反馈分享游戏 build、EXE SHA-256、UE4SS 版本、MOD 版本、可复现步骤和必要日志。分享前移除本机路径、账号和其他私人信息。`Diagnose` 中的游戏路径用于本机定位。启动日志用于确认入口已执行，功能验收以游戏内行为为准。
